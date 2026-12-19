import AppKit

extension NSColor {
    static let annotationRed = NSColor(srgbRed: 1, green: 0.24, blue: 0.21, alpha: 1)
    static let editorWorkspace = NSColor(name: nil) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? NSColor(srgbRed: 0.10, green: 0.105, blue: 0.115, alpha: 1) :
                      NSColor(srgbRed: 0.91, green: 0.915, blue: 0.925, alpha: 1)
    }
}

extension Tool {
    var shortcut: String {
        switch self {
        case .move: return "v"
        case .arrow: return "a"
        case .line: return "l"
        case .box: return "r"
        case .oval: return "o"
        case .pen: return "p"
        case .text: return "t"
        case .highlight: return "h"
        case .step: return "s"
        case .cover: return "b"
        case .crop: return "c"
        }
    }

    var guidance: String {
        switch self {
        case .move: return "Click a mark to edit it"
        case .box: return "Drag to draw. Hold Shift for a square"
        case .oval: return "Drag to draw. Hold Shift for a circle"
        case .text: return "Click to add text"
        case .step: return "Click to number a step"
        case .cover: return "Drag to hide sensitive details"
        case .highlight: return "Drag over the area to highlight"
        case .crop: return "Drag to keep an area. Hold Shift for a square"
        default: return "Drag to draw"
        }
    }
}

/// Borderless controls retain NSButton's tracking, keyboard activation and accessibility.
final class EditorButton: ActionButton {
    private var hovering = false { didSet { needsDisplay = true } }
    var onHover: ((Bool) -> Void)?
    var swatch: NSColor?
    override var alignmentRectInsets: NSEdgeInsets { .init() }

    init(_ title: String, _ symbol: String? = nil, hint: String? = nil,
         width: CGFloat? = nil, height: CGFloat = 32, action: @escaping () -> Void) {
        super.init(title, symbol, hint: hint, action: action)
        isBordered = false
        focusRingType = .exterior
        let type = NSFont.systemFont(ofSize: 13, weight: .medium)
        font = type
        if let symbol { image = icon(symbol, hint ?? title, title.isEmpty ? 16 : 13) }
        let contentWidth = (title as NSString).size(withAttributes: [.font: type]).width + (image.map { $0.size.width + 6 } ?? 0)
        size(width ?? (title.isEmpty ? height : ceil(contentWidth) + 24), height)
        if !title.isEmpty { setAccessibilityLabel(title) }
        if let hint { setAccessibilityHelp(hint) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }
    required init?(coder: NSCoder) { fatalError() }
    override func mouseEntered(with event: NSEvent) { hovering = true; onHover?(true) }
    override func mouseExited(with event: NSEvent) { hovering = false; onHover?(false) }

    private var shape: NSBezierPath {
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height/2, yRadius: bounds.height/2)
    }
    override func drawFocusRingMask() { shape.fill() }
    override var focusRingMaskBounds: NSRect { bounds }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        if isHighlighted, NSApp.currentEvent?.type == .leftMouseDown,
           !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let t = NSAffineTransform()
            t.translateX(by: bounds.midX * 0.03, yBy: bounds.midY * 0.03)
            t.scale(by: 0.97)
            t.concat()
        }

        if let swatch {
            let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 5, dy: 5))
            swatch.setFill()
            circle.fill()
            NSColor.labelColor.withAlphaComponent(0.22).setStroke()
            circle.lineWidth = 0.75
            circle.stroke()
            if state == .on || hovering || isHighlighted {
                let ring = NSBezierPath(ovalIn: bounds.insetBy(dx: 1.5, dy: 1.5))
                (state == .on ? NSColor.labelColor : NSColor.secondaryLabelColor).setStroke()
                ring.lineWidth = state == .on ? 1.75 : 1
                ring.stroke()
            }
            return
        }

        let selected = state == .on
        if selected {
            NSColor.captureAction.withAlphaComponent(0.16).setFill()
            shape.fill()
            NSColor.captureAction.withAlphaComponent(0.48).setStroke()
            NSBezierPath(ovalIn: bounds.insetBy(dx: 0.5, dy: 0.5)).stroke()
        }
        if isEnabled && (hovering || isHighlighted) {
            NSColor.labelColor.withAlphaComponent(isHighlighted ? 0.16 : 0.07).setFill()
            shape.fill()
        }
        // NSButton's borderless image-leading layout pins the symbol to the left edge.
        // Center the symbol and title as a unit, including when the zoom label changes.
        let ink: NSColor
        if !isEnabled { ink = .secondaryLabelColor }
        else if selected { ink = .captureAction }
        else { ink = .labelColor }
        let attrs: [NSAttributedString.Key: Any] = [.font: font ?? NSFont.systemFont(ofSize: 13), .foregroundColor: ink]
        let text = title as NSString
        let textSize = text.size(withAttributes: attrs)
        let gap: CGFloat = title.isEmpty || image == nil ? 0 : 6
        var x = (bounds.width - textSize.width - (image?.size.width ?? 0) - gap) / 2
        if let image {
            let symbol = image.withSymbolConfiguration(.init(paletteColors: [ink])) ?? image
            let rect = NSRect(x: x, y: (bounds.height - symbol.size.height) / 2, width: symbol.size.width, height: symbol.size.height)
            symbol.draw(in: backingAlignedRect(rect, options: .alignAllEdgesNearest), from: .zero,
                        operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            x += symbol.size.width + gap
        }
        text.draw(at: CGPoint(x: x, y: (bounds.height - textSize.height)/2), withAttributes: attrs)
    }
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
        ("Blue", NSColor(srgbRed: 0.18, green: 0.54, blue: 1, alpha: 1)),
        ("Purple", NSColor(srgbRed: 0.66, green: 0.38, blue: 0.98, alpha: 1)),
        ("Black", .black), ("White", .white)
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
            let button = EditorButton("", hint: name, height: 28) { [weak self] in self?.onPick?(color) }
            button.swatch = color
            button.setButtonType(.toggle)
            buttons.append(button)
            addArrangedSubview(button)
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

final class MarkSizePicker: NSPopUpButton {
    private var displayedTool: Tool?

    func display(_ tool: Tool, weight: CGFloat) {
        var widths: [CGFloat] = [2, 5, 8, 12]
        if !widths.contains(weight) { widths.append(weight); widths.sort() }
        if displayedTool == tool, widths.count == numberOfItems,
           let index = itemArray.firstIndex(where: { $0.representedObject as? CGFloat == weight }) {
            selectItem(at: index)
            return
        }
        displayedTool = tool
        let name = tool == .text ? "Text size" : tool == .step ? "Step diameter" : "Stroke width"
        setAccessibilityLabel(name)
        toolTip = name
        font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        removeAllItems()
        for width in widths {
            let pixels = tool.pixels(for: width)
            let item = NSMenuItem(title: "\(pixels.formatted()) px", action: nil, keyEquivalent: "")
            item.representedObject = width
            item.image = tool == .text || tool == .step ? icon(tool.symbol, name, 12) : stroke(width)
            menu?.addItem(item)
            if width == weight { select(item) }
        }
    }

    private func stroke(_ width: CGFloat) -> NSImage {
        let sample = NSImage(size: NSSize(width: 23, height: 16), flipped: false) { rect in
            let h = min(max(1, width), 12)
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: (16 - h)/2), xRadius: h/2, yRadius: h/2).fill()
            return true
        }
        sample.isTemplate = true
        return sample
    }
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
        let scale = percent ? value/100 : value/(editingWidth ? original.width : original.height)
        if editingWidth || locked.state == .on { output.width = (original.width * scale).rounded() }
        if !editingWidth || locked.state == .on { output.height = (original.height * scale).rounded() }
        if locked.state == .on {
            let other = editingWidth ? heightField : widthField
            other.doubleValue = percent ? value : (editingWidth ? output.height : output.width)
        }
    }
}
