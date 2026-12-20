import AppKit
import CoreImage

/// Undo snapshots share the decoded pixels. A saved document never needs access to the original file.
final class EmbeddedImage: Codable, Equatable {
    let image: CGImage
    private let data: Data
    init(_ image: CGImage) throws {
        try Raster.checkSize(image.width, image.height)
        self.image = image
        data = try Raster.encode(image)
    }
    init(from decoder: Decoder) throws {
        data = try decoder.singleValueContainer().decode(Data.self)
        guard let provider = CGDataProvider(data: data as CFData),
            let decoded = CGImage(
                pngDataProviderSource: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { throw Notice("Couldn’t read an added image.") }
        try Raster.checkSize(decoded.width, decoded.height)
        image = decoded
    }
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(data)
    }
    static func == (lhs: EmbeddedImage, rhs: EmbeddedImage) -> Bool { lhs === rhs || lhs.data == rhs.data }
}

extension CGContext {
    func drawFlipped(_ image: CGImage, in rect: CGRect) {
        saveGState()
        translateBy(x: rect.minX, y: rect.maxY)
        scaleBy(x: 1, y: -1)
        draw(image, in: CGRect(origin: .zero, size: rect.size))
        restoreGState()
    }
}

private enum ImageEffect {
    static let context = CIContext(options: [.cacheIntermediates: false])
    static func apply(_ image: CGImage, radius: CGFloat, pixelate: Bool = false) throws -> CGImage {
        let source = CIImage(cgImage: image)
        let input = source.clampedToExtent()
        let result =
            pixelate
            ? input.applyingFilter(
                "CIPixellate",
                parameters: [
                    kCIInputScaleKey: max(2, radius),
                    kCIInputCenterKey: CIVector(x: radius / 2, y: radius / 2),
                ])
            : input.applyingGaussianBlur(sigma: radius)
        guard let output = context.createCGImage(result, from: source.extent) else {
            throw Notice("Couldn’t render the image effect.")
        }
        return output
    }
}

struct Backdrop: Codable, Equatable {
    enum Fill: String, Codable { case gradient, solid, wallpaper, blurred, clear }
    var fill = Fill.gradient
    var colors: [[CGFloat]] = [[0.23, 0.37, 0.92], [0.85, 0.45, 0.88]]
    var wallpaper: EmbeddedImage?
    var padding: CGFloat = 64
    var inset: CGFloat = 0
    var radius: CGFloat = 16
    var shadow: CGFloat = 22
    var ratio: CGFloat = 0
    var alignment = 4

    func frame(for size: CGSize) -> CGRect {
        let span = padding + inset
        let w = size.width + 2 * span, h = size.height + 2 * span
        let width = ratio > 0 ? max(w, (h * ratio).rounded()) : w
        let height = ratio > 0 ? max(h, (w / ratio).rounded()) : h
        let x = span + ((width - w) * CGFloat(alignment % 3) / 2).rounded()
        let y = span + ((height - h) * CGFloat(alignment / 3) / 2).rounded()
        return CGRect(x: -x, y: -y, width: width, height: height)
    }

    func validate() throws {
        guard colors.count >= 2, colors.count <= 8,
            colors.allSatisfy({ $0.count == 3 && $0.allSatisfy { (0...1).contains($0) } }),
            [padding, inset, radius, shadow].allSatisfy({ (0...4096).contains($0) && $0.rounded() == $0 }),
            ratio == 0 || (0.05...20).contains(ratio), (0...8).contains(alignment),
            fill != .wallpaper || wallpaper != nil
        else { throw Notice("Invalid background settings.") }
    }

    func compose(_ flat: CGImage) throws -> CGImage {
        let size = CGSize(width: flat.width, height: flat.height)
        let frame = frame(for: size)
        let rect = CGRect(origin: .zero, size: frame.size)
        let card = CGRect(x: -frame.minX, y: -frame.minY, width: size.width, height: size.height)
        let c = try Raster.bitmap(Int(frame.width), Int(frame.height))
        c.translateBy(x: 0, y: frame.height)
        c.scaleBy(x: 1, y: -1)
        switch fill {
        case .clear: break
        case .solid:
            c.setFillColor(NSColor(rgb: colors[0]).cgColor)
            c.fill(rect)
        case .gradient:
            if let gradient = CGGradient(
                colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                colors: colors.map { NSColor(rgb: $0).cgColor } as CFArray, locations: nil)
            {
                c.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: rect.width, y: rect.height), options: [])
            }
        case .wallpaper, .blurred:
            // The blurred backdrop is derived from the flattened crop, including any covers.
            let photo = try fill == .blurred ? ImageEffect.apply(flat, radius: 28) : wallpaper?.image
            if let photo {
                let scale = max(rect.width / CGFloat(photo.width), rect.height / CGFloat(photo.height))
                let w = CGFloat(photo.width) * scale, h = CGFloat(photo.height) * scale
                c.drawFlipped(photo, in: CGRect(x: (rect.width - w) / 2, y: (rect.height - h) / 2, width: w, height: h))
            }
        }
        let outer = card.insetBy(dx: -inset, dy: -inset)
        func shape(_ rect: CGRect, _ corner: CGFloat) -> CGPath {
            let r = min(rect.width / 2, rect.height / 2, corner)
            return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        }
        if shadow > 0 || inset > 0 {
            c.saveGState()
            // Only paint the frame outside the image, preserving transparent pixels.
            c.addRect(rect)
            c.addPath(shape(card, radius))
            c.clip(using: .evenOdd)
            if shadow > 0 {
                c.setShadow(
                    offset: CGSize(width: 0, height: -shadow / 3), blur: shadow,
                    color: CGColor(gray: 0, alpha: 0.5))
            }
            c.addPath(shape(outer, radius + inset))
            c.setFillColor(CGColor(gray: 1, alpha: inset > 0 ? 0.8 : 1))
            c.fillPath()
            c.restoreGState()
        }
        c.addPath(shape(card, radius))
        c.clip()
        c.drawFlipped(flat, in: card)
        guard let result = c.makeImage() else { throw Notice("Couldn’t render the background.") }
        return result
    }
}

struct Drawing: Codable, Equatable {
    var marks: [Mark] = []
    var crop: CGRect
    var output: CGSize
    var background: Backdrop?
    var orientation: CGAffineTransform?
    var hasCover: Bool { marks.contains { $0.tool == .cover } }
    var hasFixedFrame: Bool { (background?.ratio ?? 0) > 0 }
    var spotlightOpacity: CGFloat? {
        marks.lazy.filter { $0.tool == .spotlight }.map { $0.appearance.opacity }.max()
    }
    var needsComposite: Bool { background != nil || marks.contains { $0.tool == .pixelate || $0.tool == .blur } }

    // Canvas coordinates are in source pixels, including the space around the cropped image.
    var bounds: CGRect {
        guard let background else { return crop }
        return background.frame(for: crop.size).offsetBy(dx: crop.minX, dy: crop.minY)
    }
    init(image: CGImage) {
        output = CGSize(width: image.width, height: image.height)
        crop = CGRect(origin: .zero, size: output)
    }
    mutating func reorient(_ image: CGImage, flip: Bool) {
        let nativeSize = output == bounds.size
        let current = orientation ?? .identity
        let size = CGRect(x: 0, y: 0, width: image.width, height: image.height).applying(current).size
        let t =
            flip
            ? CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: size.width, ty: 0)
            : CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: size.width)
        orientation = current.concatenating(t)
        if orientation == .identity { orientation = nil }
        crop = crop.applying(t)
        for i in marks.indices {
            let box = marks[i].box
            marks[i].points = marks[i].points.map { $0.applying(t) }
            if marks[i].tool == .image {
                let turn =
                    flip
                    ? CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 1, ty: 0)
                    : CGAffineTransform(a: 0, b: -1, c: 1, d: 0, tx: 0, ty: 1)
                let previous = marks[i].photoOrientation ?? .identity
                marks[i].photoOrientation = previous.concatenating(turn)
            }
            if marks[i].tool == .text {
                let center = CGPoint(x: box.midX, y: box.midY).applying(t)
                marks[i].points[0] = CGPoint(x: center.x - box.width / 2, y: center.y - box.height / 2)
            }
        }
        // A fixed background stays in its chosen orientation as the image turns.
        if nativeSize {
            output = bounds.size
        } else if !flip && !hasFixedFrame {
            output = CGSize(width: output.height, height: output.width)
        }
    }

    func validate(_ image: CGImage) throws {
        try background?.validate()
        let t = orientation ?? .identity
        let extent = CGRect(x: 0, y: 0, width: image.width, height: image.height).applying(t)
        guard [t.a, t.b, t.c, t.d].allSatisfy({ [-1, 0, 1].contains($0) }),
            abs(t.a * t.d - t.b * t.c) == 1, t.a * t.c + t.b * t.d == 0, extent.origin == .zero,
            extent.contains(crop), !crop.isEmpty, crop == crop.integral,
            [output.width, output.height].allSatisfy({ (1...32768).contains($0) && $0.rounded() == $0 }),
            marks.allSatisfy({ mark in
                if let turn = mark.photoOrientation {
                    let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
                    guard unit.applying(turn) == unit, abs(turn.a * turn.d - turn.b * turn.c) == 1 else { return false }
                }
                return (0.1...1024).contains(mark.width) && !mark.points.isEmpty && mark.color.count == 3
                    && mark.color.allSatisfy { (0...1).contains($0) } && mark.text.count < 10_000
                    && (0...1).contains(mark.appearance.opacity) && (mark.tool != .image || mark.photo != nil)
                    && mark.points.allSatisfy { abs($0.x) < 1_000_000 && abs($0.y) < 1_000_000 }
            })
        else { throw Notice("The project contains invalid dimensions or marks.") }
        try Raster.checkSize(Int(bounds.width), Int(bounds.height))
        try Raster.checkSize(Int(output.width), Int(output.height))
    }

    // A bitmap is needed for filters. Ordinary vector marks can be previewed directly at any zoom.
    func paint(_ image: CGImage, in c: CGContext) throws {
        c.saveGState()
        defer { c.restoreGState() }
        c.translateBy(x: -crop.minX, y: -crop.minY)
        c.saveGState()
        if let orientation { c.concatenate(orientation) }
        c.drawFlipped(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        c.restoreGState()
        // Paint one mask at the top spotlight layer. This includes pasted images
        // underneath it and leaves subsequent annotations at full brightness.
        let maskIndex = marks.lastIndex { $0.tool == .spotlight }
        for (index, mark) in marks.enumerated() {
            if mark.tool == .spotlight {
                guard index == maskIndex, let opacity = spotlightOpacity else { continue }
                c.saveGState()
                // Intersect complements to keep overlapping openings bright.
                for spot in marks where spot.tool == .spotlight {
                    c.addRect(crop)
                    if spot.appearance.ellipse { c.addEllipse(in: spot.box) } else { c.addRect(spot.box) }
                    c.clip(using: .evenOdd)
                }
                c.setFillColor(CGColor(gray: 0, alpha: opacity))
                c.fill(crop)
                c.restoreGState()
            } else if mark.tool == .pixelate || mark.tool == .blur {
                let region = mark.box.integral.intersection(crop)
                if region.isEmpty { continue }
                let offset = region.offsetBy(dx: -crop.minX, dy: -crop.minY)
                guard let underlying = c.makeImage()?.cropping(to: offset) else {
                    throw Notice("Couldn’t apply the effect.")
                }
                let result = try ImageEffect.apply(underlying, radius: mark.width, pixelate: mark.tool == .pixelate)
                c.saveGState()
                c.setBlendMode(.copy)
                c.drawFlipped(result, in: region)
                c.restoreGState()
            } else {
                mark.paint()
            }
        }
    }

    func render(_ image: CGImage, atNativeSize: Bool = false) throws -> CGImage {
        try validate(image)
        let c = try Raster.bitmap(Int(crop.width), Int(crop.height))
        c.translateBy(x: 0, y: crop.height)
        c.scaleBy(x: 1, y: -1)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        try paint(image, in: c)
        guard let flat = c.makeImage() else { throw Notice("Couldn’t flatten your changes.") }
        let result = try background?.compose(flat) ?? flat
        if atNativeSize || output == bounds.size { return result }
        return try Raster.resize(result, width: Int(output.width), height: Int(output.height))
    }
}
