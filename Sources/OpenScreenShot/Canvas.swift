import AppKit

final class EditorScrollView: NSScrollView {
    var inkLocked = true

    override func scrollWheel(with event: NSEvent) {
        if inkLocked, let canvas = documentView as? Canvas, canvas.tool.freehand { return }
        super.scrollWheel(with: event)
    }
}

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

final class Canvas: NSView, NSTextViewDelegate {
    enum Zoom: Equatable { case fit, actual, closer, farther, factor(CGFloat) }
    let source: CGImage
    private let initialDrawing: Drawing
    private(set) var drawing: Drawing
    var tool: Tool = .arrow {
        didSet {
            guard tool != oldValue else { return }
            endTyping()
            resetGesture()
            if let cropStart {
                drawing = cropStart
                self.cropStart = nil
                cropOutput = nil
            }
            if tool == .crop {
                previousTool = oldValue
                cropStart = drawing
                cropRect = drawing.crop
                cropRatio = 0
            }
            changed?()
            window?.invalidateCursorRects(for: self)
        }
    }
    private var inks: [Tool: NSColor] = [.marker: .systemYellow, .highlight: .systemYellow]
    private var weights: [Tool: CGFloat] = [.pixelate: 14, .blur: 12, .marker: 28, .text: 8, .step: 6]
    private var styles: [Tool: MarkStyle] = [:]
    var color: NSColor {
        get { inks[tool] ?? .annotationBlue }
        set { inks[tool] = newValue }
    }
    var weight: CGFloat {
        get { weights[tool] ?? 5 }
        set { weights[tool] = newValue }
    }
    var style: MarkStyle {
        var result = selectedMark?.appearance ?? styles[tool] ?? .initial(tool)
        if (selectedMark?.tool ?? tool) == .spotlight, let opacity = drawing.spotlightOpacity {
            result.opacity = opacity
        }
        return result
    }
    var alphabetic = false
    private var nextCounter = 1
    private(set) var zoom: CGFloat = 1
    var changed: (() -> Void)?
    var command: ((String) -> Void)?
    var zoomCommand: ((Zoom) -> Void)?
    private(set) var selected: Int?
    var selectedMark: Mark? {
        guard let selected, drawing.marks.indices.contains(selected) else { return nil }
        return drawing.marks[selected]
    }
    private var draft: Mark?
    private var original: Drawing?
    private var anchor: CGPoint?
    private var lastPointer: CGPoint?
    private var spaceHeld = false
    private var pan: (pointer: CGPoint, origin: CGPoint)?
    private var handle: Int?
    private typealias Snapshot = (drawing: Drawing, nextCounter: Int, alphabetic: Bool)
    private var snapshot: Snapshot {
        get { (drawing, nextCounter, alphabetic) }
        set { (drawing, nextCounter, alphabetic) = newValue }
    }
    private var past: [Snapshot] = []
    private var future: [Snapshot] = []
    private var cached: (Drawing, CGImage)?
    private var input: NSTextView?
    private var typing: Mark?
    private var editingIndex: Int?
    private var previousTool = Tool.arrow
    private var cropStart: Drawing?
    private var cropAnchor: CGRect?
    private(set) var cropRect = CGRect.zero
    var cropRatio: CGFloat = 0
    var snap = true
    var isCropping: Bool { cropStart != nil }
    var dirty: Bool { input != nil || isCropping || drawing != initialDrawing }
    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(source: CGImage, drawing: Drawing) {
        self.source = source
        initialDrawing = drawing
        self.drawing = drawing
        super.init(frame: .zero)
        if let label = drawing.marks.last(where: { $0.tool == .step })?.text {
            resumeCounter(after: label)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityLabel("Screenshot canvas")
        registerForDraggedTypes([.fileURL, .png, .tiff])
        wantsLayer = true
        clipsToBounds = true
        let shade = NSShadow()
        shade.shadowBlurRadius = 6
        shade.shadowOffset = NSSize(width: 0, height: -2)
        shade.shadowColor = NSColor.black.withAlphaComponent(0.42)
        shadow = shade
    }
    required init?(coder: NSCoder) { fatalError() }

    override func resetCursorRects() {
        if spaceHeld || pan != nil {
            addCursorRect(visibleRect, cursor: pan == nil ? .openHand : .closedHand)
            return
        }
        addCursorRect(visibleRect, cursor: tool == .move ? .arrow : tool == .text ? .iBeam : .crosshair)
    }

    func endPan() {
        guard spaceHeld || pan != nil else { return }
        pan = nil
        spaceHeld = false
        window?.invalidateCursorRects(for: self)
    }

    override func resignFirstResponder() -> Bool {
        endPan()
        return super.resignFirstResponder()
    }

    override func keyUp(with event: NSEvent) {
        guard event.keyCode == 49 else { return super.keyUp(with: event) }
        spaceHeld = false
        window?.invalidateCursorRects(for: self)
    }

    func updateZoom(_ value: CGFloat) {
        guard value.isFinite && value > 0 else { return }
        zoom = value
        setFrameSize(CGSize(width: drawing.bounds.width * zoom, height: drawing.bounds.height * zoom))
        positionInput()
        needsDisplay = true
    }
    func commit(_ state: Drawing) {
        guard drawing != state else { return }
        past.append(snapshot)
        if past.count > 100 { past.removeFirst() }
        future.removeAll()
        drawing = state
        if selectedMark == nil { selected = nil }
        changed?()
        needsDisplay = true
    }
    func undoEdit() {
        if isCropping {
            endCrop(apply: false)
            return
        }
        guard anchor == nil, let last = past.popLast() else { return }
        future.append(snapshot)
        snapshot = last
        selected = nil
        changed?()
        needsDisplay = true
    }
    func redoEdit() {
        guard !isCropping, anchor == nil, let next = future.popLast() else { return }
        past.append(snapshot)
        snapshot = next
        selected = nil
        changed?()
        needsDisplay = true
    }

    func applyStyle(
        color newColor: NSColor? = nil, weight newWeight: CGFloat? = nil,
        options: MarkStyle? = nil
    ) {
        let kind = selectedMark?.tool ?? tool
        let canChangeWidth = kind.usesWeight || kind == .blur || kind == .pixelate
        guard kind.usesInk || canChangeWidth || kind == .spotlight else { return }
        var state = drawing
        if kind == .spotlight, let options, options.opacity != style.opacity {
            for i in state.marks.indices where state.marks[i].tool == .spotlight {
                state.marks[i].appearance.opacity = options.opacity
            }
        }
        if let index = selected {
            if let newColor, kind.usesInk { state.marks[index].color = newColor.rgb }
            if let newWeight, canChangeWidth { state.marks[index].width = newWeight }
            if let options { state.marks[index].style = options }
        } else {
            if let newColor, kind.usesInk { color = newColor }
            if let newWeight, canChangeWidth { weight = newWeight }
            if let options { styles[tool] = options }
        }
        if state == drawing { changed?() } else { commit(state) }
    }

    func chooseVariant(_ kind: Tool) {
        if let selected, selectedMark?.tool.group == kind.group {
            var next = drawing
            next.marks[selected].tool = kind
            next.marks[selected].width = weights[kind] ?? 5
            commit(next)
        } else {
            tool = kind
        }
    }

    func editSelected(_ action: String) {
        guard let index = selected, drawing.marks.indices.contains(index) else { return }
        var s = drawing
        var mark = s.marks[index]
        switch action {
        case "Delete":
            s.marks.remove(at: index)
            selected = nil
        case "Duplicate":
            mark.translate(dx: 16, dy: 16)
            s.marks.append(mark)
            selected = s.marks.count - 1
        case "Front":
            s.marks.remove(at: index)
            s.marks.append(mark)
            selected = s.marks.count - 1
        case "Back":
            s.marks.remove(at: index)
            s.marks.insert(mark, at: 0)
            selected = 0
        default: return
        }
        commit(s)
    }
    func setCounter(_ value: Int) {
        if let selected, selectedMark?.tool == .step {
            var state = drawing
            state.marks[selected].text = counterText(value)
            commit(state)
        } else {
            nextCounter = value
            changed?()
        }
    }
    private func resumeCounter(after label: String) {
        // Project labels can be arbitrary text. Bound the conversion before accumulating base 26.
        guard !label.isEmpty, label.utf8.count <= 9 else { return }
        if let number = Int(label), number > 0 {
            nextCounter = number + 1
        } else if label.utf8.allSatisfy({ (65...90).contains($0) }) {
            alphabetic = true
            nextCounter = label.utf8.reduce(0) { $0 * 26 + Int($1 - 64) } + 1
        }
        let used = Set(drawing.marks.filter { $0.tool == .step }.map(\.text))
        while used.contains(counterText(nextCounter)) { nextCounter += 1 }
    }
    private func counterText(_ value: Int) -> String {
        guard alphabetic, value > 0 else { return String(value) }
        var n = value, result = ""
        while n > 0 {
            n -= 1
            result = String(UnicodeScalar(65 + n % 26)!) + result
            n /= 26
        }
        return result
    }

    private func resetGesture() {
        endPan()
        if let original { drawing = original }
        if let cropAnchor { cropRect = cropAnchor }
        cropAnchor = nil
        original = nil
        draft = nil
        anchor = nil
        lastPointer = nil
        selected = nil
        handle = nil
        needsDisplay = true
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 49, anchor == nil,
            event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            spaceHeld = true
            window?.invalidateCursorRects(for: self)
            return
        }
        if event.keyCode == 53, let pan {
            scroll(pan.origin)
            endPan()
            return
        }
        if event.keyCode == 53 {
            if isCropping && anchor == nil {
                endCrop(apply: false)
            } else {
                resetGesture()
                changed?()
            }
            return
        }
        guard anchor == nil, event.modifierFlags.intersection([.command, .control, .option]).isEmpty else {
            return super.keyDown(with: event)
        }
        if event.keyCode == 36 || event.keyCode == 76 {
            if isCropping { endCrop(apply: true) } else { command?("copy") }
            return
        }
        if event.charactersIgnoringModifiers?.lowercased() == "b" {
            command?("background")
            return
        }
        if isCropping { return }
        if event.keyCode == 51 || event.keyCode == 117 {
            editSelected("Delete")
            return
        }
        if let key = event.charactersIgnoringModifiers?.lowercased() {
            if key == "i" {
                command?("insert")
                return
            }
            if key == "o" {
                tool = .oval
                return
            }
            if key == "s" {
                tool = .step
                return
            }
            if let match = Tool.allCases.first(where: { $0.shortcut == key }) {
                tool = match
                return
            }
        }
        if let selected, (123...126).contains(event.keyCode) {
            let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
            var next = drawing
            next.marks[selected].translate(
                dx: event.keyCode == 123 ? -step : event.keyCode == 124 ? step : 0,
                dy: event.keyCode == 126 ? -step : event.keyCode == 125 ? step : 0)
            commit(next)
            return
        }
        super.keyDown(with: event)
    }
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self || window?.firstResponder === window,
            event.modifierFlags.contains(.command), event.modifierFlags.intersection([.control, .option]).isEmpty,
            anchor == nil
        else { return super.performKeyEquivalent(with: event) }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "z": event.modifierFlags.contains(.shift) ? redoEdit() : undoEdit()
        case "+", "=": zoomCommand?(.closer)
        case "-": zoomCommand?(.farther)
        case "0": zoomCommand?(.fit)
        case "1": zoomCommand?(.actual)
        case "d" where !isCropping: editSelected("Duplicate")
        case "c" where !isCropping: command?("copy")
        case "s" where !isCropping: command?(event.modifierFlags.contains(.shift) ? "project" : "save")
        case "v" where !isCropping: _ = pasteImage(from: .general)
        case "r": command?("resize")
        default: return super.performKeyEquivalent(with: event)
        }
        return true
    }

    func insert(_ image: CGImage, at center: CGPoint? = nil) throws {
        guard !isCropping else { return }
        endTyping()
        let photo = try EmbeddedImage(image)
        let area = drawing.crop
        let scale = min(1, 0.72 * area.width / CGFloat(image.width), 0.72 * area.height / CGFloat(image.height))
        let width = max(1, (scale * CGFloat(image.width)).rounded())
        let height = max(1, (scale * CGFloat(image.height)).rounded())
        let x = min(area.maxX - width, max(area.minX, ((center?.x ?? area.midX) - width / 2).rounded()))
        let y = min(area.maxY - height, max(area.minY, ((center?.y ?? area.midY) - height / 2).rounded()))
        var next = drawing
        next.marks.append(
            Mark(
                tool: .image, points: [CGPoint(x: x, y: y), CGPoint(x: x + width, y: y + height)],
                color: [0, 0, 0], width: 1, photo: photo))
        tool = .move
        selected = next.marks.count - 1
        commit(next)
        window?.makeFirstResponder(self)
    }
    func pasteImage(from board: NSPasteboard, at point: CGPoint? = nil) -> Bool {
        do {
            if let url = (board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL])?
                .first
            {
                try insert(Raster.read(url), at: point)
            } else if let ns = NSImage(pasteboard: board),
                let image = ns.cgImage(forProposedRect: nil, context: nil, hints: nil)
            {
                try insert(image, at: point)
            } else {
                return false
            }
            return true
        } catch {
            report(error)
            return false
        }
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { isCropping ? [] : .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        pasteImage(from: sender.draggingPasteboard, at: point(sender.draggingLocation))
    }

    private func point(_ location: CGPoint) -> CGPoint {
        let p = convert(location, from: nil)
        let area = drawing.crop
        return CGPoint(
            x: min(area.maxX, max(area.minX, p.x / zoom + drawing.bounds.minX)),
            y: min(area.maxY, max(area.minY, p.y / zoom + drawing.bounds.minY)))
    }

    // Use the actual canvas location, font and ink while typing. Keep the editor itself out of exports.
    private func startTyping(_ mark: Mark, index: Int? = nil) {
        anchor = nil
        editingIndex = index
        typing = mark
        let text = NSTextView(frame: .zero)
        text.isRichText = false
        text.drawsBackground = false
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.textContainer?.lineFragmentPadding = 0
        text.textContainerInset = .zero
        text.string = mark.text
        text.isVerticallyResizable = true
        text.textColor = mark.attributes[.foregroundColor] as? NSColor
        text.insertionPointColor = text.textColor ?? mark.ink
        text.delegate = self
        text.setAccessibilityLabel("Annotation text")
        input = text
        addSubview(text)
        positionInput()
        window?.makeFirstResponder(text)
        text.selectAll(nil)
        needsDisplay = true
    }

    private func positionInput() {
        guard let input, let typing, let p = typing.points.first, let font = typing.attributes[.font] as? NSFont else {
            return
        }
        input.font = NSFontManager.shared.convert(font, toSize: max(1, font.pointSize * zoom))
        let x = (p.x - drawing.bounds.minX) * zoom, y = (p.y - drawing.bounds.minY) * zoom
        let dimensions = ((input.string + " ") as NSString).size(withAttributes: [.font: input.font ?? font])
        input.frame = CGRect(
            x: x, y: y, width: min(max(50, dimensions.width + 8), max(50, bounds.width - x)),
            height: max(30, dimensions.height + 6))
        input.textContainer?.widthTracksTextView = false
        input.textContainer?.containerSize = NSSize(width: 1_000_000, height: 1_000_000)
    }

    func textDidChange(_ notification: Notification) { positionInput() }

    func endTyping(cancel: Bool = false) {
        guard let input, var mark = typing else { return }
        let index = editingIndex
        self.input = nil
        typing = nil
        editingIndex = nil
        input.delegate = nil
        input.removeFromSuperview()
        needsDisplay = true
        guard !cancel else { return }
        mark.text = String(input.string.prefix(9999))
        var next = drawing
        if let index, next.marks.indices.contains(index) {
            if mark.text.isEmpty {
                next.marks.remove(at: index)
                selected = nil
            } else {
                next.marks[index] = mark
            }
        } else if !mark.text.isEmpty {
            next.marks.append(mark)
        }
        commit(next)
    }
    func textDidEndEditing(_ notification: Notification) { endTyping() }
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        if selector == #selector(NSResponder.insertNewline(_:)), NSEvent.modifierFlags.contains(.shift) {
            textView.insertNewlineIgnoringFieldEditor(nil)
            return true
        }
        guard selector == #selector(NSResponder.insertNewline(_:)) || selector == #selector(NSResponder.cancelOperation(_:))
        else { return false }
        endTyping(cancel: selector == #selector(NSResponder.cancelOperation(_:)))
        window?.makeFirstResponder(self)
        return true
    }

    private func hit(_ p: CGPoint) -> Int? {
        drawing.marks.lastIndex { mark in
            let tolerance = 7 / zoom + mark.width / 2
            if mark.tool == .line || mark.tool == .arrow || mark.tool.freehand {
                var points = mark.points
                if mark.tool == .arrow, mark.appearance.arrow == .curved, let a = points.first, let b = points.last {
                    let mid = mark.bend
                    points = (0...32).map { n in
                        let t = CGFloat(n) / 32, s = 1 - t
                        let x = s * a.x + t * b.x + 4 * t * s * (mid.x - (a.x + b.x) / 2)
                        let y = s * a.y + t * b.y + 4 * t * s * (mid.y - (a.y + b.y) / 2)
                        return CGPoint(x: x, y: y)
                    }
                }
                return zip(points, points.dropFirst()).contains { a, b in
                    let dx = b.x - a.x, dy = b.y - a.y
                    let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / max(0.001, dx * dx + dy * dy)))
                    return hypot(a.x + t * dx - p.x, a.y + t * dy - p.y) <= tolerance
                }
            }
            return mark.box.insetBy(dx: -7 / zoom, dy: -7 / zoom).contains(p)
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        guard !isCropping else { return nil }
        endTyping()
        let index = hit(point(event.locationInWindow))
        if let index {
            tool = .move
            selected = index
            changed?()
            needsDisplay = true
        }
        let menu = NSMenu()
        menu.autoenablesItems = false
        if let index {
            for (name, key) in [
                ("Duplicate", "Duplicate"), ("Bring to front", "Front"), ("Send to back", "Back"), ("Delete", "Delete"),
            ] {
                let item = MenuAction(name) { [weak self] in self?.editSelected(key) }
                item.isEnabled = key != "Back" || index > 0
                if key == "Front" { item.isEnabled = index < drawing.marks.count - 1 }
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }
        menu.addItem(MenuAction("Undo") { [weak self] in self?.undoEdit() })
        menu.items.last?.isEnabled = canUndo
        menu.addItem(MenuAction("Redo") { [weak self] in self?.redoEdit() })
        menu.items.last?.isEnabled = canRedo
        menu.addItem(MenuAction("Resize…") { [weak self] in self?.command?("resize") })
        return menu
    }

    override func mouseDown(with event: NSEvent) {
        endTyping()
        window?.makeFirstResponder(self)
        if spaceHeld, let clip = enclosingScrollView?.contentView {
            pan = (event.locationInWindow, clip.bounds.origin)
            window?.invalidateCursorRects(for: self)
            return
        }
        let p = point(event.locationInWindow)
        anchor = p
        lastPointer = p
        handle = nil
        if isCropping {
            cropAnchor = cropRect
            handle = cropHandles.firstIndex { hypot(p.x - $0.x, p.y - $0.y) <= 10 / zoom }
            if handle == nil && cropRect != drawing.crop && cropRect.contains(p) { handle = 8 }
            return
        }
        if tool == .move {
            handle = selectedMark?.handles.firstIndex { hypot(p.x - $0.x, p.y - $0.y) <= 9 / zoom }
            if handle == nil { selected = hit(p) }
            if let index = selected {
                let mark = drawing.marks[index]
                if event.clickCount == 2 && mark.tool == .text {
                    startTyping(mark, index: index)
                } else {
                    original = drawing
                }
            }
            changed?()
            needsDisplay = true
            return
        }
        let location = convert(event.locationInWindow, from: nil)
        let localCrop = drawing.crop.offsetBy(dx: -drawing.bounds.minX, dy: -drawing.bounds.minY)
        guard localCrop.contains(CGPoint(x: location.x / zoom, y: location.y / zoom)) else {
            anchor = nil
            return
        }
        var m = Mark(tool: tool, points: [p, p], color: color.rgb, width: weight, style: style)
        if tool == .text {
            startTyping(m)
            return
        }
        if tool == .step {
            m.text = counterText(nextCounter)
            var s = drawing
            s.marks.append(m)
            anchor = nil
            commit(s)
            nextCounter += 1
        } else {
            draft = m
        }
    }

    override func mouseDragged(with event: NSEvent) {
        updateGesture(with: event)
    }

    private func updateGesture(with event: NSEvent) {
        if let pan {
            // Use window coordinates because the canvas itself moves during a hand drag.
            let p = event.locationInWindow
            scroll(CGPoint(x: pan.origin.x + pan.pointer.x - p.x, y: pan.origin.y + p.y - pan.pointer.y))
            return
        }
        guard let anchor else { return }
        let p = point(event.locationInWindow)
        // Coalesced drags can stop short of the release. Preserve the preview when
        // only a modifier changed, and don't resize on a stationary handle click.
        if event.type == .leftMouseUp && p == lastPointer { return }
        lastPointer = p
        let shift = event.modifierFlags.contains(.shift)
        if isCropping {
            dragCrop(to: p, anchor: anchor, square: shift, snapping: snap && !event.modifierFlags.contains(.command))
            changed?()
        } else if var m = draft {
            if tool.freehand {
                m.points.append(p)
            } else if shift && (tool == .line || tool == .arrow) {
                let angle = (atan2(p.y - anchor.y, p.x - anchor.x) / (.pi / 4)).rounded() * (.pi / 4)
                let length = hypot(p.x - anchor.x, p.y - anchor.y)
                m.points[1] = CGPoint(x: anchor.x + length * cos(angle), y: anchor.y + length * sin(angle))
            } else if shift {
                let dx = p.x - anchor.x, dy = p.y - anchor.y, span = min(abs(dx), abs(dy))
                m.points[1] = CGPoint(x: anchor.x + (dx < 0 ? -span : span), y: anchor.y + (dy < 0 ? -span : span))
            } else {
                m.points[1] = p
            }
            draft = m
        } else if let index = selected, let original {
            var m = original.marks[index]
            if let handle {
                if m.tool == .arrow || m.tool == .line {
                    guard let first = m.points.first, let last = m.points.last else { return }
                    if handle == 2 {
                        m.points = [first, p, last]
                    } else {
                        m.points[handle == 0 ? 0 : m.points.count - 1] = p
                    }
                } else {
                    let box = m.box
                    let base = box.corners[(handle + 2) % 4]
                    var sx = box.width > 0 ? (p.x - base.x) / (box.corners[handle].x - base.x) : 1
                    var sy = box.height > 0 ? (p.y - base.y) / (box.corners[handle].y - base.y) : 1
                    if shift || (m.tool == .image && !event.modifierFlags.contains(.option)) {
                        let scale = max(0.01, min(abs(sx), abs(sy)))
                        sx = scale
                        sy = scale
                    }
                    m.points = m.points.map { CGPoint(x: base.x + ($0.x - base.x) * sx, y: base.y + ($0.y - base.y) * sy) }
                }
            } else {
                m.translate(dx: p.x - anchor.x, dy: p.y - anchor.y)
            }
            drawing.marks[index] = m
        }
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        updateGesture(with: event)
        if pan != nil {
            pan = nil
            window?.invalidateCursorRects(for: self)
            return
        }
        defer {
            draft = nil
            anchor = nil
            lastPointer = nil
            original = nil
            handle = nil
            cropAnchor = nil
            needsDisplay = true
        }
        if let old = original {
            let updated = drawing
            drawing = old
            commit(updated)
            return
        }
        guard let m = draft, max(m.box.width, m.box.height) > 1 || m.tool.freehand else { return }
        var state = drawing
        state.marks.append(m)
        commit(state)
    }

    var pendingOutput: CGSize {
        if let cropOutput { return cropOutput }
        if !isCropping || cropRect == drawing.crop { return drawing.output }
        var next = drawing
        next.crop = cropRect
        return next.bounds.size
    }

    func setBackground(_ value: Backdrop?) throws {
        var next = drawing
        next.background = value
        if cropOutput == nil && next.bounds.size != drawing.bounds.size {
            next.output = next.bounds.size
        }
        try next.validate(source)
        if isCropping {
            drawing = next
            changed?()
            needsDisplay = true
        } else {
            commit(next)
        }
    }

    func resize(to size: CGSize) throws {
        var next = drawing
        next.output = size
        try next.validate(source)
        if isCropping {
            drawing = next
            cropOutput = size
            changed?()
        } else {
            commit(next)
        }
    }

    private var cropOutput: CGSize?
    func endCrop(apply: Bool) {
        guard let start = cropStart else { return }
        var state = drawing
        state.output = cropOutput ?? pendingOutput
        state.crop = cropRect
        if apply {
            do { try state.validate(source) } catch {
                report(error)
                return
            }
        }
        drawing = start
        cropStart = nil
        cropOutput = nil
        tool = previousTool
        if apply { commit(state) }
    }
    func reorient(flip: Bool) {
        guard isCropping else { return }
        let rect = cropRect
        let area = drawing.crop
        var next = drawing
        next.reorient(source, flip: flip)
        do { try next.validate(source) } catch {
            report(error)
            return
        }
        drawing = next
        if flip {
            cropRect.origin.x = next.crop.minX + area.maxX - rect.maxX
        } else {
            cropRect = CGRect(
                x: next.crop.minX + rect.minY - area.minY, y: next.crop.minY + area.maxX - rect.maxX,
                width: rect.height, height: rect.width)
            if cropRatio > 0 { cropRatio = 1 / cropRatio }
            if !next.hasFixedFrame, let size = cropOutput {
                cropOutput = CGSize(width: size.height, height: size.width)
            }
        }
        changed?()
        needsDisplay = true
    }
    func setCropSize(_ size: CGSize) {
        let area = drawing.crop
        // Fit the two axes together before rounding to whole source pixels.
        let width = cropRatio > 0 ? min(size.width, area.width, area.height * cropRatio) : size.width
        let height = cropRatio > 0 ? width / cropRatio : size.height
        let w = min(area.width, max(1, width.rounded())), h = min(area.height, max(1, height.rounded()))
        cropRect = CGRect(
            x: max(area.minX, min(area.maxX - w, (cropRect.midX - w / 2).rounded())),
            y: max(area.minY, min(area.maxY - h, (cropRect.midY - h / 2).rounded())), width: w, height: h)
        changed?()
        needsDisplay = true
    }
    func setCropRatio(_ ratio: CGFloat) {
        cropRatio = ratio
        guard ratio > 0 else { return }
        let area = drawing.crop
        setCropSize(CGSize(width: min(area.width, area.height * ratio), height: min(area.height, area.width / ratio)))
    }
    private var cropHandles: [CGPoint] {
        let r = cropRect
        return r.corners + [
            CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.midY),
            CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.midY),
        ]
    }
    private func dragCrop(to point: CGPoint, anchor: CGPoint, square: Bool, snapping: Bool) {
        guard let old = cropAnchor else { return }
        let area = drawing.crop
        var p = point
        if snapping {
            if abs(p.x - area.minX) < 6 / zoom { p.x = area.minX }
            if abs(p.x - area.maxX) < 6 / zoom { p.x = area.maxX }
            if abs(p.y - area.minY) < 6 / zoom { p.y = area.minY }
            if abs(p.y - area.maxY) < 6 / zoom { p.y = area.maxY }
        }
        if handle == 8 {
            cropRect.origin.x = min(area.maxX - old.width, max(area.minX, (old.minX + p.x - anchor.x).rounded()))
            cropRect.origin.y = min(area.maxY - old.height, max(area.minY, (old.minY + p.y - anchor.y).rounded()))
            return
        }
        var base = anchor
        if let handle {
            base = old.corners[(handle + 2) % 4]
            switch handle {
            case 4: p.x = old.minX
            case 5: p.y = old.minY
            case 6: p.x = old.maxX
            case 7: p.y = old.maxY
            default: break
            }
        }
        let ratio = square ? 1 : cropRatio
        if ratio > 0 {
            let farX = p.x < base.x ? base.x - area.minX : area.maxX - base.x
            let farY = p.y < base.y ? base.y - area.minY : area.maxY - base.y
            let requested: CGFloat
            if handle == 4 || handle == 6 {
                requested = abs(p.y - base.y) * ratio
            } else if handle == 5 || handle == 7 {
                requested = abs(p.x - base.x)
            } else {
                requested = min(abs(p.x - base.x), abs(p.y - base.y) * ratio)
            }
            let w = min(farX, farY * ratio, requested)
            p = CGPoint(x: base.x + (p.x < base.x ? -w : w), y: base.y + (p.y < base.y ? -w / ratio : w / ratio))
        }
        let rect = CGRect(x: min(p.x, base.x), y: min(p.y, base.y), width: abs(p.x - base.x), height: abs(p.y - base.y))
        if rect.width >= 1 && rect.height >= 1 { cropRect = rect.integral.intersection(area) }
    }
    private func drawCrop() {
        let rect = cropRect
        let path = NSBezierPath(rect: drawing.bounds)
        path.appendRect(rect)
        path.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.55).setFill()
        path.fill()
        let grid = NSBezierPath(rect: rect)
        for i in [CGFloat(1) / 3, CGFloat(2) / 3] {
            let x = rect.minX + rect.width * i, y = rect.minY + rect.height * i
            grid.move(to: CGPoint(x: x, y: rect.minY))
            grid.line(to: CGPoint(x: x, y: rect.maxY))
            grid.move(to: CGPoint(x: rect.minX, y: y))
            grid.line(to: CGPoint(x: rect.maxX, y: y))
        }
        NSColor.white.withAlphaComponent(0.85).setStroke()
        grid.lineWidth = 1 / zoom
        grid.stroke()
        let edges = NSBezierPath()
        edges.lineWidth = 3 / zoom
        edges.lineCapStyle = .round
        for (i, p) in cropHandles.enumerated() {
            let x = min(rect.width / 4, 14 / zoom), y = min(rect.height / 4, 14 / zoom)
            if i < 4 {
                edges.move(to: CGPoint(x: p.x + (p.x == rect.minX ? x : -x), y: p.y))
                edges.line(to: p)
                edges.line(to: CGPoint(x: p.x, y: p.y + (p.y == rect.minY ? y : -y)))
            } else {
                let dx = i % 2 == 0 ? x / 2 : 0, dy = i % 2 == 1 ? y / 2 : 0
                edges.move(to: CGPoint(x: p.x - dx, y: p.y - dy))
                edges.line(to: CGPoint(x: p.x + dx, y: p.y + dy))
            }
        }
        NSColor.white.setStroke()
        edges.stroke()
    }
    private func drawSelection(_ mark: Mark) {
        if mark.tool != .arrow && mark.tool != .line {
            let border = NSBezierPath(rect: mark.box.insetBy(dx: -2 / zoom, dy: -2 / zoom))
            NSColor.black.withAlphaComponent(0.65).setStroke()
            border.lineWidth = 2 / zoom
            border.stroke()
            NSColor.white.setStroke()
            border.lineWidth = 1 / zoom
            border.stroke()
        }
        for p in mark.handles {
            let circle = NSBezierPath(
                ovalIn: CGRect(x: p.x - 4 / zoom, y: p.y - 4 / zoom, width: 8 / zoom, height: 8 / zoom))
            NSColor.white.setFill()
            circle.fill()
            NSColor.annotationBlue.setStroke()
            circle.lineWidth = 1.5 / zoom
            circle.stroke()
        }
    }

    private static let transparency = NSColor(
        patternImage: NSImage(size: CGSize(width: 20, height: 20), flipped: false) { rect in
            NSColor(white: 0.21, alpha: 1).setFill()
            rect.fill()
            NSColor(white: 0.28, alpha: 1).setFill()
            CGRect(x: 0, y: 0, width: 10, height: 10).fill()
            CGRect(x: 10, y: 10, width: 10, height: 10).fill()
            return true
        })

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        c.saveGState()
        defer { c.restoreGState() }
        c.clip(to: bounds)
        Self.transparency.setFill()
        bounds.fill()
        c.scaleBy(x: zoom, y: zoom)
        var scene = drawing
        if let editingIndex { scene.marks.remove(at: editingIndex) }
        let overlay =
            draft != nil && scene.needsComposite && scene.background == nil && draft?.tool != .spotlight
            && draft?.tool.group != .pixelate && draft?.tool != .cover
        if let draft, !overlay { scene.marks.append(draft) }
        do {
            if scene.needsComposite {
                if cached?.0 != scene { cached = (scene, try scene.render(source, atNativeSize: true)) }
                if let image = cached?.1 { c.drawFlipped(image, in: CGRect(origin: .zero, size: scene.bounds.size)) }
            } else {
                cached = nil
                try scene.paint(source, in: c)
            }
        } catch {
            (error.localizedDescription as NSString).draw(
                at: CGPoint(x: 12, y: 12), withAttributes: [.foregroundColor: NSColor.white])
            return
        }
        c.translateBy(x: -scene.bounds.minX, y: -scene.bounds.minY)
        if overlay { draft?.paint() }
        if isCropping { drawCrop() }
        if let mark = selectedMark, input == nil { drawSelection(mark) }
    }
}
