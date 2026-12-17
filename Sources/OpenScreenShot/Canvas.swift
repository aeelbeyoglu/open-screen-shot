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
    let source: CGImage
    private(set) var drawing: Drawing
    var tool: Tool = .arrow { didSet { selected = nil; needsDisplay = true } }
    var color = NSColor.systemRed
    var weight: CGFloat = 5
    var zoom: CGFloat = 1
    var changed: (() -> Void)?
    var command: ((String) -> Void)?
    private var selected: Int?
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
    }
    required init?(coder: NSCoder) { fatalError() }

    func updateZoom(_ value: CGFloat) {
        zoom = max(0.01, min(value, 6))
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
    private var rgb: [CGFloat] {
        let c = color.usingColorSpace(.sRGB) ?? .red
        return [c.redComponent, c.greenComponent, c.blueComponent]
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
        case "Style": mark.color = rgb; mark.width = weight; s.marks[index] = mark
        default: return
        }
        commit(s)
    }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 51 || event.keyCode == 117 { editSelected("Delete"); return }
        if event.keyCode == 53 {
            if let original { drawing = original }
            original = nil; draft = nil; anchor = nil; selected = nil; needsDisplay = true
            return
        }
        super.keyDown(with: event)
    }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard event.modifierFlags.contains(.command) else { return super.performKeyEquivalent(with: event) }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "z": event.modifierFlags.contains(.shift) ? redoEdit() : undoEdit()
        case "d": editSelected("Duplicate")
        case "c": command?("copy")
        case "s": command?("save")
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
                resizing = mark.tool != .text && mark.tool != .step && hypot(p.x - mark.box.maxX, p.y - mark.box.maxY) <= 10 / zoom
                original = drawing
                if event.clickCount == 2 && mark.tool == .text {
                    original = nil
                    if let text = askText(mark.text) {
                        var s = drawing; s.marks[index].text = text; commit(s)
                    }
                }
            }
            needsDisplay = true
            return
        }
        var m = Mark(tool: tool, points: [p, p], color: rgb, width: weight)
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
        if let selected, drawing.marks.indices.contains(selected) {
            let box = drawing.marks[selected].box
            NSColor.controlAccentColor.set()
            let border = NSBezierPath(rect: box.insetBy(dx: -2/zoom, dy: -2/zoom))
            border.lineWidth = 1.5 / zoom
            border.stroke()
            CGRect(x: box.maxX - 4/zoom, y: box.maxY - 4/zoom, width: 8/zoom, height: 8/zoom).fill()
        }
        c.restoreGState()
    }
}
