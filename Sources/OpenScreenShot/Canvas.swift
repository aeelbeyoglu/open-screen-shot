import AppKit

final class CenteredClip: NSClipView {
    override func constrainBoundsRect(_ proposed: NSRect) -> NSRect {
        var rect = super.constrainBoundsRect(proposed)
        if let doc = documentView {
            if doc.frame.width < rect.width { rect.origin.x = (doc.frame.width - rect.width) / 2 }
            if doc.frame.height < rect.height { rect.origin.y = (doc.frame.height - rect.height) / 2 }
        }
        return rect
    }
}

final class Canvas: NSView {
    enum Zoom { case fit, actual, closer, farther }
    let source: CGImage
    private(set) var drawing: Drawing
    var tool: Tool = .arrow {
        didSet {
            guard tool != oldValue else { return }
            cancelGesture()
            window?.invalidateCursorRects(for: self)
        }
    }
    var color = NSColor.annotationRed
    var weight: CGFloat = 5
    private(set) var zoom: CGFloat = 1
    var changed: (() -> Void)?
    var command: ((String) -> Void)?
    var zoomCommand: ((Zoom) -> Void)?
    private(set) var selected: Int?
    var selectedMark: Mark? {
        guard let selected, drawing.marks.indices.contains(selected) else { return nil }
        return drawing.marks[selected]
    }
    var canRedo: Bool { !future.isEmpty }
    private var draft: Mark?
    private var original: Drawing?
    private var anchor: CGPoint?
    private var resizing = false
    private var past: [Drawing] = []
    private var future: [Drawing] = []
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    var dirty: Bool { !past.isEmpty }

    init(source: CGImage, drawing: Drawing) {
        self.source = source
        self.drawing = drawing
        super.init(frame: .zero)
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Screenshot canvas")
    }
    required init?(coder: NSCoder) { fatalError() }

    override func resetCursorRects() {
        addCursorRect(visibleRect, cursor: tool == .move ? .arrow : tool == .text ? .iBeam : .crosshair)
    }

    func updateZoom(_ value: CGFloat) {
        guard value.isFinite && value > 0 else { return }
        zoom = value
        setFrameSize(CGSize(width: drawing.crop.width * zoom, height: drawing.crop.height * zoom))
        needsDisplay = true
    }
    func commit(_ state: Drawing) {
        guard drawing != state else { return }
        past.append(drawing)
        if past.count > 100 { past.removeFirst() }
        future.removeAll()
        drawing = state
        changed?()
        needsDisplay = true
    }
    func undoEdit() {
        guard let last = past.popLast() else { return }
        future.append(drawing); drawing = last
        selected = nil; changed?(); needsDisplay = true
    }
    func redoEdit() {
        guard let next = future.popLast() else { return }
        past.append(drawing); drawing = next
        selected = nil; changed?(); needsDisplay = true
    }
    private func rgb(_ color: NSColor) -> [CGFloat] {
        let c = color.usingColorSpace(.sRGB) ?? .red
        return [c.redComponent, c.greenComponent, c.blueComponent].map { max(0, min(1, $0)) }
    }

    // A color change must preserve the selected mark's width, including custom project values.
    func applyStyle(color newColor: NSColor? = nil, weight newWeight: CGFloat? = nil) {
        let kind = selectedMark?.tool ?? tool
        guard kind != .cover, kind != .crop, kind != .move else { return }
        if let index = selected {
            var state = drawing
            if let newColor { state.marks[index].color = rgb(newColor) }
            if let newWeight, kind != .highlight { state.marks[index].width = newWeight }
            commit(state)
        } else {
            if let newColor { color = newColor }
            if let newWeight, kind != .highlight { weight = newWeight }
            changed?()
        }
    }

    func editSelected(_ action: String) {
        guard let index = selected, drawing.marks.indices.contains(index) else { return }
        var s = drawing
        var mark = s.marks[index]
        switch action {
        case "Delete": s.marks.remove(at: index); selected = nil
        case "Duplicate": mark.translate(dx: 16, dy: 16); s.marks.append(mark); selected = s.marks.count - 1
        case "Front": s.marks.remove(at: index); s.marks.append(mark); selected = s.marks.count - 1
        case "Back": s.marks.remove(at: index); s.marks.insert(mark, at: 0); selected = 0
        default: return
        }
        commit(s)
    }
    private func cancelGesture() {
        if let original { drawing = original }
        original = nil; draft = nil; anchor = nil; selected = nil
        changed?()
        needsDisplay = true
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { cancelGesture(); return }
        guard anchor == nil, event.modifierFlags.intersection([.command, .control, .option]).isEmpty else {
            return super.keyDown(with: event)
        }
        if event.keyCode == 51 || event.keyCode == 117 { editSelected("Delete"); return }
        if let key = event.charactersIgnoringModifiers?.lowercased(),
           let match = Tool.allCases.first(where: { $0.shortcut == key }) {
            tool = match
            return
        }
        if let selected, (123...126).contains(event.keyCode) {
            let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
            var next = drawing
            next.marks[selected].translate(dx: event.keyCode == 123 ? -step : event.keyCode == 124 ? step : 0,
                                           dy: event.keyCode == 126 ? -step : event.keyCode == 125 ? step : 0)
            commit(next)
            return
        }
        super.keyDown(with: event)
    }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command), event.modifierFlags.intersection([.control, .option]).isEmpty,
              anchor == nil else { return super.performKeyEquivalent(with: event) }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "z": event.modifierFlags.contains(.shift) ? redoEdit() : undoEdit()
        case "d": editSelected("Duplicate")
        case "c": command?("copy")
        case "s": command?("save")
        case "+", "=": zoomCommand?(.closer)
        case "-": zoomCommand?(.farther)
        case "0": zoomCommand?(.fit)
        case "1": zoomCommand?(.actual)
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }
    private func point(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: min(drawing.crop.maxX, max(drawing.crop.minX, p.x / zoom + drawing.crop.minX)),
                       y: min(drawing.crop.maxY, max(drawing.crop.minY, p.y / zoom + drawing.crop.minY)))
    }
    private func askText(_ value: String) -> String? {
        let field = NSTextField(string: value)
        field.frame.size = CGSize(width: 300, height: 26)
        field.placeholderString = "Type a label"
        guard alert("Text", "", ["Apply", "Cancel"], accessory: field) == 0,
              !field.stringValue.isEmpty else { return nil }
        return field.stringValue
    }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let p = point(event)
        anchor = p
        if tool == .move {
            selected = drawing.marks.lastIndex(where: { $0.box.insetBy(dx: -7 / zoom, dy: -7 / zoom).contains(p) })
            if let index = selected {
                let mark = drawing.marks[index]
                resizing = mark.canResize && hypot(p.x - mark.box.maxX, p.y - mark.box.maxY) <= 10 / zoom
                original = drawing
                if event.clickCount == 2 && mark.tool == .text {
                    original = nil; anchor = nil
                    if let text = askText(mark.text) {
                        var s = drawing; s.marks[index].text = text; commit(s)
                    }
                }
            }
            changed?()
            needsDisplay = true
            return
        }
        var m = Mark(tool: tool, points: [p, p], color: rgb(color), width: weight)
        if tool == .text {
            guard let text = askText("") else { anchor = nil; return }
            m.text = text
        }
        if tool == .step { m.text = "\(drawing.marks.filter { $0.tool == .step }.count + 1)" }
        if tool == .text || tool == .step {
            var s = drawing; s.marks.append(m); commit(s); anchor = nil
        } else { draft = m }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let anchor else { return }
        let p = point(event)
        if var m = draft {
            if tool == .pen { m.points.append(p) }
            else if event.modifierFlags.contains(.shift) && [.crop, .box, .oval].contains(tool) {
                let dx = p.x - anchor.x, dy = p.y - anchor.y
                let span = min(abs(dx), abs(dy))
                m.points[1] = CGPoint(x: anchor.x + (dx < 0 ? -span : span), y: anchor.y + (dy < 0 ? -span : span))
            } else { m.points[1] = p }
            draft = m
        } else if let index = selected, let original {
            var m = original.marks[index]
            let box = m.box
            if resizing {
                m.points = m.points.map { old in
                    CGPoint(x: box.width > 0 ? box.minX + (old.x - box.minX) * (p.x - box.minX) / box.width : old.x,
                            y: box.height > 0 ? box.minY + (old.y - box.minY) * (p.y - box.minY) / box.height : old.y)
                }
            } else { m.translate(dx: p.x - anchor.x, dy: p.y - anchor.y) }
            drawing.marks[index] = m
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        defer { draft = nil; anchor = nil; original = nil; needsDisplay = true }
        if let old = original {
            let updated = drawing; drawing = old; commit(updated); return
        }
        guard let m = draft, max(m.box.width, m.box.height) > 1 else { return }
        var s = drawing
        if tool == .crop {
            let rect = m.box.integral.intersection(s.crop)
            guard rect.width > 1, rect.height > 1 else { return }
            s.crop = rect; s.output = rect.size
        } else { s.marks.append(m) }
        commit(s)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.saveGState()
        c.scaleBy(x: zoom, y: zoom)
        drawing.paint(source, in: c)
        c.translateBy(x: -drawing.crop.minX, y: -drawing.crop.minY)
        draft?.paint()
        if draft?.tool == .crop, let rect = draft?.box {
            let path = NSBezierPath(rect: drawing.crop)
            path.appendRect(rect); path.windingRule = .evenOdd
            NSColor.black.withAlphaComponent(0.42).setFill(); path.fill()
            NSColor.white.setStroke(); let edge = NSBezierPath(rect: rect); edge.lineWidth = 1 / zoom; edge.stroke()
        }
        if let mark = selectedMark {
            let box = mark.box
            let border = NSBezierPath(rect: box.insetBy(dx: -3/zoom, dy: -3/zoom))
            NSColor.black.withAlphaComponent(0.65).setStroke()
            border.lineWidth = 3 / zoom
            border.stroke()
            NSColor.white.setStroke()
            border.lineWidth = 1.5 / zoom
            border.stroke()
            if mark.canResize {
                let handle = NSBezierPath(ovalIn: CGRect(x: box.maxX - 4/zoom, y: box.maxY - 4/zoom,
                                                         width: 9/zoom, height: 9/zoom))
                NSColor.white.setFill()
                handle.fill()
                NSColor.black.withAlphaComponent(0.8).setStroke()
                handle.lineWidth = 1.5 / zoom
                handle.stroke()
            }
        }
        c.restoreGState()
    }
}
