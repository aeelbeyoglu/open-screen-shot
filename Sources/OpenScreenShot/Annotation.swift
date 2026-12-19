import AppKit

enum Tool: String, Codable, CaseIterable {
    case move = "Select", arrow = "Arrow", line = "Line", box = "Rectangle", oval = "Ellipse"
    case pen = "Pen", text = "Text", highlight = "Highlight", step = "Step", cover = "Cover", crop = "Crop"
    var symbol: String {
        switch self {
        case .move: return "cursorarrow"
        case .arrow: return "arrow.up.right"
        case .line: return "line.diagonal"
        case .box: return "rectangle"
        case .oval: return "circle"
        case .pen: return "pencil.tip"
        case .text: return "textformat"
        case .highlight: return "highlighter"
        case .step: return "1.circle"
        case .cover: return "rectangle.fill"
        case .crop: return "crop"
        }
    }

    // Projects store a common weight. Show the rendered size for text and numbered steps.
    func pixels(for weight: CGFloat) -> CGFloat {
        switch self {
        case .text: return max(9, weight * 4.5)
        case .step: return weight * 8
        default: return weight
        }
    }
}

struct Mark: Codable, Equatable {
    let tool: Tool
    var points: [CGPoint]
    var color: [CGFloat]
    var width: CGFloat
    var text = ""
    var canResize: Bool { tool != .text && tool != .step }

    var ink: NSColor {
        guard color.count == 3 else { return .black }
        return NSColor(srgbRed: color[0], green: color[1], blue: color[2], alpha: 1)
    }
    var box: CGRect {
        guard let first = points.first else { return .zero }
        if tool == .text {
            let size = (text as NSString).size(withAttributes: attributes)
            return CGRect(origin: first, size: size)
        }
        if tool == .step {
            let diameter = tool.pixels(for: width)
            return CGRect(x: first.x - diameter/2, y: first.y - diameter/2, width: diameter, height: diameter)
        }
        return points.dropFirst().reduce(CGRect(origin: first, size: .zero)) {
            $0.union(CGRect(origin: $1, size: .zero))
        }
    }

    private var textColor: NSColor {
        guard tool == .step, color.count == 3 else { return ink }
        // Step numbers need to contrast with the chosen ink, even on white and yellow.
        func linear(_ c: CGFloat) -> CGFloat {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(color[0]) + 0.7152 * linear(color[1]) + 0.0722 * linear(color[2])
        let threshold: CGFloat = Tool.text.pixels(for: width) >= 18 ? 0.30 : 0.18
        return luminance > threshold ? .black : .white
    }

    private var attributes: [NSAttributedString.Key: Any] {
        [.font: NSFont.systemFont(ofSize: Tool.text.pixels(for: width), weight: .semibold),
         .foregroundColor: textColor]
    }

    mutating func translate(dx: CGFloat, dy: CGFloat) {
        points = points.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
    }

    func paint() {
        guard let a = points.first, let b = points.last else { return }
        let path = NSBezierPath()
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.lineWidth = width
        ink.set()
        switch tool {
        case .arrow, .line:
            path.move(to: a); path.line(to: b)
            if tool == .arrow {
                let angle = atan2(b.y - a.y, b.x - a.x)
                let length = min(width * 5, hypot(a.x - b.x, a.y - b.y) * 0.5)
                for sign in [-1.0, 1.0] {
                    path.move(to: b)
                    path.line(to: CGPoint(x: b.x - length * cos(angle + sign * 0.55),
                                          y: b.y - length * sin(angle + sign * 0.55)))
                }
            }
        case .pen:
            path.move(to: a)
            for p in points.dropFirst() { path.line(to: p) }
        case .box: path.appendRect(box)
        case .oval: path.appendOval(in: box)
        case .text: (text as NSString).draw(at: a, withAttributes: attributes)
        case .step:
            NSBezierPath(ovalIn: box).fill()
            let size = (text as NSString).size(withAttributes: attributes)
            (text as NSString).draw(at: CGPoint(x: a.x - size.width / 2, y: a.y - size.height / 2), withAttributes: attributes)
        case .highlight:
            ink.withAlphaComponent(0.35).setFill()
            box.fill()
        case .cover:
            NSColor.black.setFill()
            box.integral.fill()
        case .move, .crop: break
        }
        path.stroke()
    }
}

struct Drawing: Codable, Equatable {
    var marks: [Mark] = []
    var crop: CGRect
    var output: CGSize
    var hasCover: Bool { marks.contains { $0.tool == .cover } }

    init(image: CGImage) {
        output = CGSize(width: image.width, height: image.height)
        crop = CGRect(origin: .zero, size: output)
    }

    func validate(_ image: CGImage) throws {
        guard CGRect(x: 0, y: 0, width: image.width, height: image.height).contains(crop), !crop.isEmpty,
              crop == crop.integral, output.width.isFinite, output.height.isFinite,
              (1...32768).contains(output.width), (1...32768).contains(output.height),
              marks.allSatisfy({ mark in
                  (0.1...1024).contains(mark.width) && !mark.points.isEmpty && mark.color.count == 3 &&
                  mark.color.allSatisfy { (0...1).contains($0) } && mark.text.count < 10_000 &&
                  mark.points.allSatisfy { abs($0.x) < 1_000_000 && abs($0.y) < 1_000_000 }
              }) else { throw Notice("The project contains invalid dimensions or marks.") }
        try Raster.checkSize(Int(output.width), Int(output.height))
    }

    // Both the editor and exports draw into a top-left, pixel-based space.
    func paint(_ image: CGImage, in c: CGContext) {
        c.saveGState()
        c.translateBy(x: -crop.minX, y: -crop.minY)
        c.saveGState()
        c.translateBy(x: 0, y: CGFloat(image.height))
        c.scaleBy(x: 1, y: -1)
        c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        c.restoreGState()
        for mark in marks { mark.paint() }
        c.restoreGState()
    }

    func render(_ image: CGImage) throws -> CGImage {
        try validate(image)
        let c = try Raster.bitmap(Int(crop.width), Int(crop.height))
        c.translateBy(x: 0, y: crop.height)
        c.scaleBy(x: 1, y: -1)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        paint(image, in: c)
        NSGraphicsContext.restoreGraphicsState()
        guard let flat = c.makeImage() else { throw Notice("Couldn’t flatten your changes.") }
        if output == crop.size { return flat }
        return try Raster.resize(flat, width: Int(output.width), height: Int(output.height))
    }
}

struct Project: Codable {
    static let fileExtension = "openscreenshot"
    static let readableExtensions = [fileExtension, "opencleanshot", "framepin"]

    let version: Int
    let base: Data
    let drawing: Drawing

    static func openIfProject(_ url: URL) throws -> (CGImage, Drawing)? {
        guard readableExtensions.contains(url.pathExtension.lowercased()) else { return nil }
        return try load(Data(contentsOf: url))
    }

    static func load(_ data: Data) throws -> (CGImage, Drawing) {
        let project = try PropertyListDecoder().decode(Project.self, from: data)
        guard project.version == 1 else { throw Notice("This \(OpenScreenShot.name) project requires a different version of the app.") }
        guard let provider = CGDataProvider(data: project.base as CFData),
              let image = CGImage(pngDataProviderSource: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw Notice("Couldn’t read the project image.") }
        try Raster.checkSize(image.width, image.height)
        try project.drawing.validate(image)
        return (image, project.drawing)
    }

    static func save(_ image: CGImage, _ drawing: Drawing) throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(Project(version: 1, base: Raster.encode(image), drawing: drawing))
    }
}
