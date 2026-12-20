import AppKit

enum Tool: String, Codable, CaseIterable {
    case move = "Select", box = "Rectangle", filled = "Filled Rectangle", oval = "Ellipse"
    case line = "Line", arrow = "Arrow", text = "Text", pixelate = "Pixelate"
    case spotlight = "Spotlight", step = "Step", pen = "Pen", marker = "Highlighter"
    case cover = "Cover", blur = "Blur", highlight = "Highlight", crop = "Crop", image = "Image"

    static let toolbar: [Tool] = [
        .move, .box, .filled, .oval, .line, .arrow, .text,
        .pixelate, .spotlight, .step, .pen, .marker,
    ]
    var group: Tool {
        switch self {
        case .blur, .cover: return .pixelate
        case .highlight: return .marker
        case .image: return .move
        default: return self
        }
    }
    var usesInk: Bool { ![.crop, .move, .image, .pixelate, .spotlight].contains(group) }
    var usesWeight: Bool { usesInk && ![.filled, .highlight].contains(self) }
    var freehand: Bool { self == .pen || self == .marker }
    var symbol: String {
        switch self {
        case .move: return "cursorarrow"
        case .arrow: return "arrow.down.left"
        case .line: return "line.diagonal"
        case .box: return "square"
        case .filled, .cover: return "square.fill"
        case .oval: return "circle"
        case .pen: return "pencil"
        case .text: return "textformat"
        case .highlight, .marker: return "highlighter"
        case .step: return "1.circle.fill"
        case .crop: return "crop"
        case .pixelate: return "checkerboard.rectangle"
        case .blur: return "drop.fill"
        case .spotlight: return "rectangle.inset.filled"
        case .image: return "photo"
        }
    }

    func pixels(for weight: CGFloat) -> CGFloat {
        switch self {
        case .text: return max(9, weight * 4.5)
        case .step: return weight * 8
        default: return weight
        }
    }
}

enum ArrowStyle: String, Codable, CaseIterable {
    case standard = "Standard", fancy = "Fancy", curved = "Curved", double = "Double", open = "Open"
}

struct MarkStyle: Codable, Equatable {
    var arrow = ArrowStyle.standard
    var dashed = false
    var rounded = false
    var ellipse = false
    var solid = false
    var opacity: CGFloat = 1
    var bold = true
    var italic = false
    var fontName: String?
    var label = false
    var square = false
    var outline = false

    static func initial(_ tool: Tool) -> Self {
        var style = MarkStyle()
        if tool == .spotlight { style.opacity = 0.4 }
        if tool == .marker || tool == .highlight { style.opacity = 0.35 }
        if tool == .text { style.bold = false }
        return style
    }
}

struct Mark: Codable, Equatable {
    var tool: Tool
    var points: [CGPoint]
    var color: [CGFloat]
    var width: CGFloat
    var text = ""
    var style: MarkStyle?
    var photo: EmbeddedImage?
    var photoOrientation: CGAffineTransform?
    // Projects written before styles had open arrowheads and semibold text.
    var appearance: MarkStyle {
        get {
            if let style { return style }
            var legacy = MarkStyle.initial(tool)
            legacy.arrow = .open
            legacy.bold = true
            return legacy
        }
        set { style = newValue }
    }
    var canResize: Bool { tool != .text && tool != .step }
    var ink: NSColor { NSColor(rgb: color) }
    var box: CGRect {
        guard let first = points.first else { return .zero }
        if tool == .text {
            return CGRect(origin: first, size: (text as NSString).size(withAttributes: attributes))
        }
        if tool == .step {
            let diameter = tool.pixels(for: width)
            return CGRect(x: first.x - diameter / 2, y: first.y - diameter / 2, width: diameter, height: diameter)
        }
        return points.dropFirst().reduce(CGRect(origin: first, size: .zero)) {
            $0.union(CGRect(origin: $1, size: .zero))
        }
    }
    var bend: CGPoint {
        guard let a = points.first, let b = points.last else { return .zero }
        if points.count == 3 { return points[1] }
        return CGPoint(x: (a.x + b.x) / 2 + (b.y - a.y) / 5, y: (a.y + b.y) / 2 - (b.x - a.x) / 5)
    }
    var handles: [CGPoint] {
        guard canResize, let a = points.first, let b = points.last else { return [] }
        if tool == .line || tool == .arrow {
            return tool == .arrow && appearance.arrow == .curved ? [a, b, bend] : [a, b]
        }
        return box.corners
    }

    private var textColor: NSColor {
        guard tool == .step && !appearance.outline || tool == .text && appearance.label,
            color.count == 3
        else { return ink }
        func linear(_ c: CGFloat) -> CGFloat {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        let luminance = 0.2126 * linear(color[0]) + 0.7152 * linear(color[1]) + 0.0722 * linear(color[2])
        let threshold: CGFloat = Tool.text.pixels(for: width) >= 18 ? 0.30 : 0.18
        return luminance > threshold ? .black : .white
    }

    var attributes: [NSAttributedString.Key: Any] {
        let size = Tool.text.pixels(for: width)
        let options = appearance
        var font = NSFont.systemFont(ofSize: size, weight: options.bold ? .semibold : .regular)
        if let family = options.fontName, let custom = NSFont(name: family, size: size) {
            font = options.bold ? NSFontManager.shared.convert(custom, toHaveTrait: .boldFontMask) : custom
        }
        var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor]
        if options.italic { attrs[.obliqueness] = 0.2 }
        return attrs
    }

    mutating func translate(dx: CGFloat, dy: CGFloat) {
        points = points.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
    }

    private func paintArrow(from a: CGPoint, to b: CGPoint, path: NSBezierPath) {
        let style = appearance.arrow
        let length = hypot(b.x - a.x, b.y - a.y)
        guard length > 0 else { return }
        let control = CGPoint(x: 2 * bend.x - (a.x + b.x) / 2, y: 2 * bend.y - (a.y + b.y) / 2)
        let head = min(width * 4.6, length * (style == .double ? 0.35 : 0.55))
        func tip(_ end: CGPoint, from origin: CGPoint) -> CGPoint {
            let angle = atan2(end.y - origin.y, end.x - origin.x)
            func at(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
                CGPoint(
                    x: end.x - head * (along * cos(angle) + across * sin(angle)),
                    y: end.y - head * (along * sin(angle) - across * cos(angle)))
            }
            let open = style == .open || style == .curved || style == .double
            let left = at(1, open ? 0.6 : 0.46), right = at(1, open ? -0.6 : -0.46)
            if open {
                path.move(to: left)
                path.line(to: end)
                path.line(to: right)
                return end
            }
            let triangle = NSBezierPath()
            triangle.move(to: left)
            triangle.line(to: end)
            triangle.line(to: right)
            if style == .fancy { triangle.line(to: at(0.72, 0)) }
            triangle.close()
            triangle.fill()
            if style == .fancy {
                let tail = NSBezierPath()
                tail.move(to: origin)
                tail.line(to: at(0.8, 0.20))
                tail.line(to: at(0.8, -0.20))
                tail.close()
                tail.fill()
            }
            return at(0.8, 0)
        }
        let end = tip(b, from: style == .curved ? control : a)
        if style == .double { _ = tip(a, from: b) }
        if style == .fancy { return }
        path.move(to: a)
        if style == .curved {
            path.curve(
                to: b, controlPoint1: CGPoint(x: (a.x + 2 * control.x) / 3, y: (a.y + 2 * control.y) / 3),
                controlPoint2: CGPoint(x: (b.x + 2 * control.x) / 3, y: (b.y + 2 * control.y) / 3))
        } else {
            path.line(to: end)
        }
    }

    func paint() {
        guard let a = points.first, let b = points.last else { return }
        let style = appearance
        let path = NSBezierPath()
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.lineWidth = width
        ink.withAlphaComponent(style.opacity).set()
        if style.dashed { path.setLineDash([width * 2, width * 2], count: 2, phase: 0) }
        switch tool {
        case .line:
            path.move(to: a)
            path.line(to: b)
        case .arrow: paintArrow(from: a, to: b, path: path)
        case .pen, .marker:
            path.move(to: a)
            for p in points.dropFirst() { path.line(to: p) }
        case .box, .filled, .oval:
            if tool == .oval {
                path.appendOval(in: box)
            } else {
                let r = style.rounded ? min(box.width / 2, box.height / 2, 15) : 0
                path.appendRoundedRect(box, xRadius: r, yRadius: r)
            }
            if tool == .filled || style.solid {
                path.fill()
                return
            }
        case .text:
            if style.label {
                let padding = max(3, width)
                NSBezierPath(roundedRect: box.insetBy(dx: -padding, dy: -padding), xRadius: 5, yRadius: 5).fill()
            }
            (text as NSString).draw(at: a, withAttributes: attributes)
        case .step:
            let shape =
                style.square ? NSBezierPath(roundedRect: box, xRadius: width, yRadius: width) : NSBezierPath(ovalIn: box)
            if style.outline {
                shape.lineWidth = width / 2
                shape.stroke()
            } else {
                shape.fill()
            }
            var attrs = attributes
            var size = (text as NSString).size(withAttributes: attrs)
            if size.width > box.width * 0.86 {
                attrs[.font] = NSFont.systemFont(
                    ofSize: Tool.text.pixels(for: width) * box.width * 0.86 / size.width, weight: .semibold)
                size = (text as NSString).size(withAttributes: attrs)
            }
            (text as NSString).draw(at: CGPoint(x: a.x - size.width / 2, y: a.y - size.height / 2), withAttributes: attrs)
        case .highlight: box.fill()
        case .cover:
            NSColor.black.setFill()
            box.integral.fill()
        case .image:
            if let photo, let c = NSGraphicsContext.current?.cgContext, !box.isEmpty {
                c.saveGState()
                c.translateBy(x: box.minX, y: box.minY)
                c.scaleBy(x: box.width, y: box.height)
                if let photoOrientation { c.concatenate(photoOrientation) }
                c.drawFlipped(photo.image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
                c.restoreGState()
            }
        case .move, .crop, .spotlight, .pixelate, .blur: break
        }
        path.stroke()
    }
}

extension CGRect {
    var corners: [CGPoint] {
        [
            CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY),
            CGPoint(x: maxX, y: maxY), CGPoint(x: minX, y: maxY),
        ]
    }
}

extension NSColor {
    convenience init(rgb: [CGFloat]) {
        let c: [CGFloat] = rgb.count == 3 ? rgb : [0, 0, 0]
        self.init(srgbRed: c[0], green: c[1], blue: c[2], alpha: 1)
    }
    var rgb: [CGFloat] {
        let c = usingColorSpace(.sRGB) ?? .black
        return [c.redComponent, c.greenComponent, c.blueComponent].map { max(0, min(1, $0)) }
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
        guard (1...2).contains(project.version) else {
            throw Notice("This \(OpenScreenShot.name) project requires a different version of the app.")
        }
        guard let provider = CGDataProvider(data: project.base as CFData),
            let image = CGImage(
                pngDataProviderSource: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw Notice("Couldn’t read the project image.") }
        try Raster.checkSize(image.width, image.height)
        try project.drawing.validate(image)
        return (image, project.drawing)
    }

    static func save(_ image: CGImage, _ drawing: Drawing) throws -> Data {
        try drawing.validate(image)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(Project(version: 2, base: Raster.encode(image), drawing: drawing))
    }
}
