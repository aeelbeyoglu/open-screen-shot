import AppKit

extension NSColor {
    static let annotationRed = NSColor(srgbRed: 1, green: 0.24, blue: 0.21, alpha: 1)
    static let annotationBlue = NSColor(srgbRed: 0, green: 122 / 255, blue: 1, alpha: 1)
    static func editorGray(_ light: CGFloat, _ dark: CGFloat) -> NSColor {
        NSColor(name: nil) { appearance in
            let v = (appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light) / 255
            return NSColor(srgbRed: v, green: v, blue: v, alpha: 1)
        }
    }
    static let editorWorkspace = editorGray(233, 29)
    static let editorBar = editorGray(249, 27)
    static let editorPill = editorGray(226, 73)
    static let editorGroup = editorGray(235, 50)
    static let editorGlyph = editorGray(50, 229)
}

extension Tool {
    var shortcut: String {
        switch self {
        case .move: return "v"
        case .arrow: return "a"
        case .line: return "l"
        case .box: return "r"
        case .filled: return "f"
        case .oval: return "e"
        case .pen: return "d"
        case .text: return "t"
        case .highlight: return "g"
        case .marker: return "m"
        case .step: return "c"
        case .cover: return "x"
        case .pixelate: return "p"
        case .spotlight: return "h"
        case .blur: return "u"
        case .crop: return "k"
        case .image: return "i"
        }
    }

    var guidance: String {
        switch self {
        case .move: return "Click a mark to edit it. Double-click text to type."
        case .box, .filled: return "Hold Shift for a square"
        case .oval: return "Hold Shift for a circle"
        case .text: return "Click to type. Shift-Return adds a line."
        case .step: return "Click to number a step"
        case .cover: return "Drag to hide sensitive details with opaque black"
        case .highlight: return "Drag over an area to highlight it"
        case .marker: return "Draw a translucent stroke"
        case .spotlight: return "Drag to keep an area bright"
        case .pixelate, .blur: return "Visual effect. Choose Cover for sensitive information."
        case .crop: return "Drag to keep an area. Return applies the crop."
        case .arrow, .line: return "Hold Shift to snap to 45°"
        default: return "Drag to draw"
        }
    }
}

final class EditorBar: NSView {
    var arrange: ((CGFloat) -> Void)?
    var footer = false
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }
    override func layout() {
        super.layout()
        arrange?(bounds.width)
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.editorBar.setFill()
        bounds.fill()
        NSColor.editorGray(200, 64).setFill()
        CGRect(x: 0, y: footer ? 0 : bounds.height - 1, width: bounds.width, height: 1).fill()
    }
}

final class ToolStrip: NSView {
    override var isFlipped: Bool { true }
    override func layout() {
        super.layout()
        let pitch = bounds.width / CGFloat(subviews.count)
        for (i, view) in subviews.enumerated() {
            view.frame = CGRect(x: CGFloat(i) * pitch, y: 0, width: pitch - 1, height: bounds.height)
        }
    }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.editorGroup.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 12, yRadius: 12).fill()
        NSColor.editorGray(211, 69).setFill()
        for i in 1..<subviews.count {
            let x = CGFloat(i) * bounds.width / CGFloat(subviews.count) - 1
            CGRect(x: x, y: 5, width: 1, height: 14).fill()
        }
    }
}

/// Borderless AppKit buttons retain keyboard activation, accessibility and platform tracking.
class EditorButton: ActionButton {
    enum Face { case pill, tool, primary, grip }
    var face = Face.pill
    var dropdown = false
    var glyph: Tool?
    var swatch: NSColor?
    var strokeWidth: CGFloat?
    var symbolSize: CGFloat = 14
    var symbolAngle: CGFloat = 0
    private var hovering = false { didSet { needsDisplay = true } }
    override var alignmentRectInsets: NSEdgeInsets { .init() }
    override var isFlipped: Bool { true }

    override init(_ title: String, _ symbol: String? = nil, hint: String? = nil, action: @escaping () -> Void = {}) {
        super.init(title, symbol, hint: hint, action: action)
        isBordered = false
        focusRingType = .exterior
        font = .systemFont(ofSize: 13, weight: .regular)
        setAccessibilityLabel(title.isEmpty ? hint : title)
        setAccessibilityHelp(hint)
        addTrackingArea(
            NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                owner: self, userInfo: nil))
    }
    required init?(coder: NSCoder) { fatalError() }
    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    override func drawFocusRingMask() { shape.fill() }
    override var focusRingMaskBounds: NSRect { bounds }
    private var shape: NSBezierPath {
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let active = state == .on || face == .primary
        let ink: NSColor = !isEnabled ? .secondaryLabelColor : active ? .white : .editorGlyph
        if active || face != .tool {
            (active ? NSColor.annotationBlue : face == .grip ? .editorGray(242, 47) : .editorPill).setFill()
            shape.fill()
        }
        if isEnabled && (hovering || isHighlighted) {
            NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.16 : 0.08).setFill()
            shape.fill()
        }
        if face == .grip {
            NSColor.editorGray(185, 88).setStroke()
            let outline = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.3, dy: 0.3), xRadius: 15, yRadius: 15)
            outline.lineWidth = 0.6
            outline.stroke()
            NSColor.editorGray(158, 100).setFill()
            for x in [CGFloat(14), bounds.width - 21] {
                for y in [CGFloat(11), 15, 19] { CGRect(x: x, y: y, width: 7, height: 1).fill() }
            }
        }
        let x = dropdown ? (bounds.width - 10) / 2 : bounds.midX, y = bounds.midY
        if dropdown {
            let cx = bounds.width - 8.5
            let arrow = NSBezierPath()
            arrow.lineCapStyle = .round
            arrow.lineJoinStyle = .round
            arrow.lineWidth = 1.4
            arrow.move(to: CGPoint(x: cx - 3, y: y - 1.5))
            arrow.line(to: CGPoint(x: cx, y: y + 1.5))
            arrow.line(to: CGPoint(x: cx + 3, y: y - 1.5))
            ink.withAlphaComponent(0.42).setStroke()
            arrow.stroke()
        }
        ink.set()
        if glyph == .arrow && dropdown {
            let arrow = NSBezierPath()
            arrow.move(to: CGPoint(x: x + 6, y: y - 6))
            arrow.line(to: CGPoint(x: x - 4, y: y + 4))
            arrow.lineWidth = 2.3
            arrow.lineCapStyle = .round
            arrow.stroke()
            arrow.move(to: CGPoint(x: x - 7, y: y + 7))
            arrow.line(to: CGPoint(x: x - 5.5, y: y - 2.5))
            arrow.line(to: CGPoint(x: x + 2.5, y: y + 5.5))
            arrow.close()
            arrow.fill()
        } else if let swatch {
            let circle = NSBezierPath(ovalIn: CGRect(x: x - 7, y: y - 7, width: 14, height: 14))
            swatch.setFill()
            circle.fill()
            NSColor.editorGray(130, 255).setStroke()
            circle.lineWidth = 1
            circle.stroke()
        } else if let width = strokeWidth {
            let sample = NSBezierPath()
            sample.move(to: CGPoint(x: x - 5, y: y + 5))
            sample.line(to: CGPoint(x: x + 5, y: y - 5))
            sample.lineWidth = min(7, max(1, width * 0.6))
            sample.lineCapStyle = .round
            sample.stroke()
        } else if let glyph {
            drawGlyph(glyph, x: x, y: y, ink: ink)
        } else if !title.isEmpty {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font ?? NSFont.systemFont(ofSize: 13),
                .foregroundColor: face == .grip
                    ? NSColor.editorGray(86, 190) : active ? .white : NSColor.editorGray(35, 255),
            ]
            let size = (title as NSString).size(withAttributes: attrs)
            (title as NSString).draw(
                at: CGPoint(x: x - size.width / 2 - (dropdown ? 2 : 0), y: y - size.height / 2 - 0.5), withAttributes: attrs)
        } else if let image {
            if symbolAngle != 0 {
                let transform = NSAffineTransform()
                transform.translateX(by: x, yBy: y)
                transform.rotate(byDegrees: symbolAngle)
                transform.translateX(by: -x, yBy: -y)
                transform.concat()
            }
            drawSymbol(image, x: x, y: y, ink: ink, size: symbolSize)
        }
    }

    private func drawSymbol(_ image: NSImage, x: CGFloat, y: CGFloat, ink: NSColor, size: CGFloat) {
        let config = NSImage.SymbolConfiguration(pointSize: size, weight: .semibold)
            .applying(.init(paletteColors: [ink]))
        let symbol = image.withSymbolConfiguration(config) ?? image
        let rect = CGRect(
            x: x - symbol.size.width / 2, y: y - symbol.size.height / 2, width: symbol.size.width, height: symbol.size.height
        )
        symbol.draw(
            in: backingAlignedRect(rect, options: .alignAllEdgesNearest), from: .zero,
            operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    private func drawGlyph(_ tool: Tool, x: CGFloat, y: CGFloat, ink: NSColor) {
        let path = NSBezierPath()
        path.lineWidth = 2
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        func point(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: x + dx, y: y + dy) }
        let square = CGRect(x: x - 4.5, y: y - 4.5, width: 9, height: 9)
        switch tool {
        case .box: path.appendRect(square)
        case .filled, .cover:
            NSBezierPath(roundedRect: square.insetBy(dx: -1, dy: -1), xRadius: 2, yRadius: 2).fill()
        case .oval: path.appendOval(in: square)
        case .line, .arrow:
            path.move(to: point(4.5, -4.5))
            path.line(to: point(-4.5, 4.5))
            if tool == .arrow {
                path.move(to: point(-4.5, -0.5))
                path.line(to: point(-4.5, 4.5))
                path.line(to: point(0.5, 4.5))
            }
        case .move:
            path.move(to: point(-4.5, -6))
            for (dx, dy) in [(4, 0), (0, 0.5), (2.5, 4.5), (-0.5, 6), (-3, 2), (-5, 4)] as [(CGFloat, CGFloat)] {
                path.line(to: point(dx, dy))
            }
            path.close()
            path.fill()
        case .pixelate:
            let checker = NSBezierPath(
                roundedRect: CGRect(x: x - 6, y: y - 6, width: 12, height: 12), xRadius: 2, yRadius: 2)
            checker.addClip()
            for i in 0...2 {
                for j in 0...2 {
                    ink.withAlphaComponent((i + j) % 2 == 0 ? 0.85 : 0.35).setFill()
                    CGRect(origin: point(CGFloat(i * 4) - 6, CGFloat(j * 4) - 6), size: CGSize(width: 4, height: 4)).fill()
                }
            }
        case .spotlight:
            let outer = CGRect(x: x - 8, y: y - 6, width: 16, height: 12)
            path.appendRoundedRect(outer, xRadius: 1, yRadius: 1)
            path.lineWidth = 1
            path.appendRect(outer.insetBy(dx: 4, dy: 3))
            path.windingRule = .evenOdd
            ink.withAlphaComponent(0.5).setFill()
            path.fill()
        case .crop:
            path.lineCapStyle = .butt
            path.move(to: point(-4, -8))
            path.line(to: point(-4, 4))
            path.line(to: point(2, 4))
            path.move(to: point(4, 8))
            path.line(to: point(4, -4))
            path.line(to: point(-2, -4))
            path.move(to: point(-8, -4))
            path.line(to: point(-6, -4))
            path.move(to: point(6, 4))
            path.line(to: point(8, 4))
        case .image:
            path.lineWidth = 1.4
            path.appendRoundedRect(CGRect(x: x - 7.75, y: y - 6.75, width: 15.5, height: 13.5), xRadius: 2.5, yRadius: 2.5)
            let picture = CGRect(x: x - 5.75, y: y - 4.75, width: 11.5, height: 9.5)
            ink.withAlphaComponent(0.35).setFill()
            NSBezierPath(roundedRect: picture, xRadius: 1.5, yRadius: 1.5).fill()
            ink.setFill()
            NSBezierPath(ovalIn: CGRect(x: x - 4, y: y - 3, width: 2.5, height: 2.5)).fill()
            let ridge = NSBezierPath()
            ridge.move(to: point(-5, 3))
            ridge.line(to: point(-2, 0.5))
            ridge.line(to: point(-0.5, 1.5))
            ridge.line(to: point(2.5, -1.5))
            ridge.line(to: point(5, 1))
            ridge.line(to: point(5, 3))
            ridge.close()
            ridge.fill()
        case .pen:
            path.lineWidth = 1.5
            path.move(to: point(-5, 5))
            path.line(to: point(-4.5, 1.5))
            path.line(to: point(2, -5))
            path.line(to: point(5, -2))
            path.line(to: point(-1.5, 4.5))
            path.close()
            path.move(to: point(-0.5, -2.5))
            path.line(to: point(2.5, 0.5))
        case .step:
            NSBezierPath(ovalIn: square.insetBy(dx: -1.5, dy: -1.5)).fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10, weight: .bold),
                .foregroundColor: state == .on ? NSColor.annotationBlue : NSColor.editorGroup,
            ]
            let size = ("1" as NSString).size(withAttributes: attrs)
            ("1" as NSString).draw(at: point(-size.width / 2, -size.height / 2), withAttributes: attrs)
        case .text, .marker:
            if tool == .marker {
                let highlighter = NSBezierPath()
                highlighter.lineWidth = 5
                highlighter.lineCapStyle = .round
                for i in -1...1 {
                    highlighter.move(to: point(i == 0 ? -5 : -3, CGFloat(i * 3) - 1))
                    highlighter.line(to: point(i == 0 ? 5 : 3, CGFloat(i * 3) - 2))
                }
                highlighter.stroke()
                NSColor.editorGroup.setFill()
            }
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: tool == .marker ? 10 : 15, weight: .bold),
                .foregroundColor: tool == .marker ? NSColor.editorGroup : ink,
            ]
            let size = ("A" as NSString).size(withAttributes: attrs)
            ("A" as NSString).draw(at: point(-size.width / 2, -size.height / 2 - 0.5), withAttributes: attrs)
        default:
            if let image { drawSymbol(image, x: x, y: y, ink: ink, size: tool == .step ? 12 : 13) }
        }
        path.stroke()
    }
}

/// Finder requests the file promise. Image editors can consume PNG directly from the drag.
final class FlattenedImagePromise: NSFilePromiseProvider {
    private var image: CGImage?
    static func make(_ image: CGImage) -> FlattenedImagePromise {
        let delegate = CapturePromise(Capture(url: nil, image: image, privateMode: true))
        let promise = FlattenedImagePromise(fileType: "public.png", delegate: delegate)
        promise.userInfo = delegate
        promise.image = image
        return promise
    }
    override func writableTypes(for pasteboard: NSPasteboard) -> [NSPasteboard.PasteboardType] {
        super.writableTypes(for: pasteboard) + [.png]
    }
    override func pasteboardPropertyList(forType type: NSPasteboard.PasteboardType) -> Any? {
        if type == .png, let image { return try? Raster.encode(image) }
        return super.pasteboardPropertyList(forType: type)
    }
}

final class ExportGrip: EditorButton, NSDraggingSource {
    var render: (() throws -> CGImage)?
    private var origin = CGPoint.zero
    override func mouseDown(with event: NSEvent) { origin = event.locationInWindow }
    override func mouseDragged(with event: NSEvent) {
        guard hypot(event.locationInWindow.x - origin.x, event.locationInWindow.y - origin.y) > 3 else { return }
        do {
            guard let image = try render?() else { return }
            let drag = NSDraggingItem(pasteboardWriter: FlattenedImagePromise.make(image))
            let scale = min(1, 160 / CGFloat(max(image.width, image.height)))
            let w = CGFloat(image.width) * scale, h = CGFloat(image.height) * scale
            drag.setDraggingFrame(
                CGRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2, width: w, height: h),
                contents: image.displayImage)
            beginDraggingSession(with: [drag], event: event, source: self)
        } catch { report(error) }
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation
    { .copy }
}

/// Keep AppKit's color panel, popover, drag and drop, and keyboard handling.
private final class CustomInkWell: NSColorWell {
    var isPreset = true { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 2, dy: 2))
        if isPreset {
            NSColor.separatorColor.setStroke()
            ring.stroke()
            let plus = NSBezierPath()
            plus.move(to: CGPoint(x: bounds.midX - 4, y: bounds.midY))
            plus.relativeLine(to: CGPoint(x: 8, y: 0))
            plus.move(to: CGPoint(x: bounds.midX, y: bounds.midY - 4))
            plus.relativeLine(to: CGPoint(x: 0, y: 8))
            plus.lineWidth = 1.5
            plus.lineCapStyle = .round
            NSColor.labelColor.setStroke()
            plus.stroke()
        } else {
            color.setFill()
            NSBezierPath(ovalIn: bounds.insetBy(dx: 5, dy: 5)).fill()
            NSColor.labelColor.setStroke()
            ring.lineWidth = 1.75
            ring.stroke()
        }
    }
}

/// Ink is stored in the project as sRGB, independent of the desktop appearance.
@MainActor final class InkPalette: NSStackView {
    static let colors: [(String, NSColor)] = [
        ("Red", .annotationRed),
        ("Yellow", NSColor(srgbRed: 1, green: 0.77, blue: 0.04, alpha: 1)),
        ("Green", NSColor(srgbRed: 0.16, green: 0.78, blue: 0.43, alpha: 1)),
        ("Blue", .annotationBlue),
        ("Purple", NSColor(srgbRed: 0.66, green: 0.38, blue: 0.98, alpha: 1)),
        ("Black", .black), ("White", .white),
    ]
    private let custom = CustomInkWell()
    private var buttons: [EditorButton] = []
    var onPick: ((NSColor) -> Void)?

    init() {
        super.init(frame: .zero)
        orientation = .horizontal
        alignment = .centerY
        spacing = 0
        for (name, color) in Self.colors {
            let button = EditorButton("", hint: name) { [weak self] in self?.onPick?(color) }
            button.face = .tool
            button.swatch = color
            button.setButtonType(.toggle)
            buttons.append(button)
            addArrangedSubview(button.size(30, 28))
        }
        custom.colorWellStyle = .minimal
        custom.supportsAlpha = false
        custom.toolTip = "Custom color"
        custom.setAccessibilityLabel("Custom color")
        custom.target = self
        custom.action = #selector(colorChanged)
        addArrangedSubview(custom.size(28, 28))
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func colorChanged() { onPick?(custom.color) }

    func display(_ color: NSColor) {
        let ink = color.usingColorSpace(.sRGB)
        for button in buttons {
            button.state = button.swatch?.usingColorSpace(.sRGB) == ink ? .on : .off
        }
        custom.isPreset = buttons.contains { $0.state == .on }
        if !custom.isActive { custom.color = color }
    }
    func deactivate() { custom.deactivate() }
}

/// Keep pixel dimensions authoritative so switching units never compounds rounding.
final class ResizeForm: NSStackView, NSTextFieldDelegate {
    let widthField = NSTextField()
    let heightField = NSTextField()
    let unit = popup(["Pixels", "Percent"])
    let locked = checkbox("Keep proportions", true)
    private let original: CGSize
    private(set) var output: CGSize
    private var percent: Bool { unit.indexOfSelectedItem == 1 }
    private let numbers = NumberFormatter()

    init(size: CGSize) {
        original = size
        output = size
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .leading
        spacing = 12
        numbers.numberStyle = .decimal
        numbers.usesGroupingSeparator = false
        numbers.maximumFractionDigits = 4
        func input(_ name: String, _ field: NSView) -> NSView {
            field.setAccessibilityLabel(name)
            return column([label(name, size: 12, color: .secondaryLabelColor), field], gap: 4)
        }
        for field in [widthField, heightField] {
            field.formatter = numbers
            field.delegate = self
            field.size(82)
        }
        unit.target = self
        unit.action = #selector(displayUnits)
        locked.target = self
        locked.action = #selector(lockChanged)
        addArrangedSubview(row([input("Width", widthField), input("Height", heightField), input("Unit", unit)]))
        addArrangedSubview(locked)
        displayUnits()
        frame.size = fittingSize
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func displayUnits() {
        widthField.doubleValue = percent ? output.width * 100 / original.width : output.width
        heightField.doubleValue = percent ? output.height * 100 / original.height : output.height
    }
    @objc private func lockChanged() {
        if locked.state == .on {
            output.height = (output.width * original.height / original.width).rounded()
            displayUnits()
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField else { return }
        let value = numbers.number(from: field.stringValue)?.doubleValue ?? 0
        let editingWidth = field === widthField
        let scale = percent ? value / 100 : value / (editingWidth ? original.width : original.height)
        if editingWidth || locked.state == .on { output.width = (original.width * scale).rounded() }
        if !editingWidth || locked.state == .on { output.height = (original.height * scale).rounded() }
        if locked.state == .on {
            let other = editingWidth ? heightField : widthField
            other.doubleValue = percent ? value : (editingWidth ? output.height : output.width)
        }
    }
}
