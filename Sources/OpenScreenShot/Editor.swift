import AppKit
import UniformTypeIdentifiers

@MainActor final class Editor: NSObject, NSWindowDelegate {
    let panel = makeWindow("Annotate", width: 940, height: 680)
    let canvas: Canvas
    let capture: Capture?
    let scroll = NSScrollView()
    private let palette = InkPalette()
    private let sizes = MarkSizePicker()
    private let context = label("", size: 12, weight: .medium, color: .secondaryLabelColor)
    private let toolName = label("", size: 12, weight: .semibold)
    private let guidance = label("", size: 12, color: .secondaryLabelColor)
    private var tools: [Tool: EditorButton] = [:]
    private var hoveredTool: Tool?
    private let front = EditorButton("", "square.3.layers.3d.top.filled", hint: "Bring to front", height: 30) {}
    private let back = EditorButton("", "square.3.layers.3d.bottom.filled", hint: "Send to back", height: 30) {}
    private lazy var selectionActions = row([
        EditorButton("", "plus.square.on.square", hint: "Duplicate (⌘D)", height: 30) { [weak self] in self?.canvas.editSelected("Duplicate") },
        front, back,
        EditorButton("", "trash", hint: "Delete (⌫)", height: 30) { [weak self] in self?.canvas.editSelected("Delete") }
    ], gap: 2)
    private let undo = EditorButton("", "arrow.uturn.backward", hint: "Undo (⌘Z)") {}
    private let redo = EditorButton("", "arrow.uturn.forward", hint: "Redo (⇧⌘Z)") {}
    private let scale = EditorButton("100%", hint: "Actual size (⌘1)", width: 54) {}
    private let zoomOut = EditorButton("", "minus", hint: "Zoom out (⌘−)", height: 28) {}
    private let zoomIn = EditorButton("", "plus", hint: "Zoom in (⌘+)", height: 28) {}
    private let dimensions = label("", size: 12, color: .secondaryLabelColor)
    private var lastCrop = CGRect.zero
    private var fitsWindow = true
    private var closed = false
    var onCommit: ((CGImage, String) -> Bool)?
    var onClose: (() -> Void)?

    init(image: CGImage, state: Drawing? = nil, capture: Capture? = nil) {
        canvas = Canvas(source: image, drawing: state ?? Drawing(image: image))
        self.capture = capture
        super.init()
        panel.minSize = NSSize(width: 805, height: 410)
        panel.titlebarAppearsTransparent = true
        panel.titlebarSeparatorStyle = .none
        scroll.contentView = CenteredClip()
        scroll.documentView = canvas
        scroll.drawsBackground = true
        scroll.backgroundColor = .editorWorkspace
        scroll.hasHorizontalScroller = true
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        panelBody([toolbar(), line(), scroll, statusBar(), line(), footer()], in: panel.contentView!, margin: 0, gap: 0)

        canvas.changed = { [weak self] in self?.refresh() }
        canvas.command = { [weak self] in self?.finish($0) }
        canvas.zoomCommand = { [weak self] in self?.zoom($0) }
        panel.delegate = self
        panel.contentView?.layoutSubtreeIfNeeded()
        refresh()
    }

    func show() {
        panel.present()
        panel.makeFirstResponder(canvas)
        zoom(.fit)
    }

    private func bar(_ views: [NSView], height: CGFloat, gap: CGFloat = 8) -> NSStackView {
        let strip = row(views, gap: gap)
        strip.edgeInsets = NSEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        return strip.size(nil, height)
    }

    private func divider() -> NSView { line().size(1, 18) }

    private func toolbar() -> NSView {
        let groups: [[Tool]] = [[.move], [.arrow, .line, .box, .oval], [.pen, .highlight, .text, .step], [.cover, .crop]]
        var items: [NSView] = []
        for group in groups {
            if !items.isEmpty { items.append(divider()) }
            items.append(row(group.map { tool in
                let help = "\(tool.rawValue) (\(tool.shortcut.uppercased()))"
                let button = EditorButton("", tool.symbol, hint: help) { [weak self] in
                    guard let self else { return }
                    self.canvas.tool = tool
                    self.tools[tool]?.state = .on
                    self.panel.makeFirstResponder(self.canvas)
                }
                button.setButtonType(.toggle)
                button.onHover = { [weak self] hovering in
                    self?.hoveredTool = hovering ? tool : nil
                    self?.updateGuidance()
                }
                tools[tool] = button
                return button
            }, gap: 2))
        }
        palette.onPick = { [weak self] color in
            self?.canvas.applyStyle(color: color)
            self?.palette.display(color)
        }
        sizes.target = self
        sizes.action = #selector(weightChanged)
        let drawing = row(items, gap: 5).size(nil, 40)
        drawing.edgeInsets = NSEdgeInsets(top: 0, left: 5, bottom: 0, right: 5)
        let style = row([context, palette, sizes.size(100, 30)], gap: 6)
        style.edgeInsets = NSEdgeInsets(top: 0, left: 9, bottom: 0, right: 9)
        style.size(nil, 40)
        let strip = bar([ControlSurface.group(drawing), spacer(), ControlSurface.group(style)], height: 56, gap: 6)
        return ControlSurface.toolbar(strip)
    }

    private func statusBar() -> NSView {
        undo.invoke = { [weak self] in self?.canvas.undoEdit() }
        redo.invoke = { [weak self] in self?.canvas.redoEdit() }
        front.invoke = { [weak self] in self?.canvas.editSelected("Front") }
        back.invoke = { [weak self] in self?.canvas.editSelected("Back") }
        guidance.setContentCompressionResistancePriority(.init(250), for: .horizontal)
        scale.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        scale.invoke = { [weak self] in self?.zoom(.actual) }
        zoomOut.invoke = { [weak self] in self?.zoom(.farther) }
        zoomIn.invoke = { [weak self] in self?.zoom(.closer) }
        let fit = EditorButton("Fit", hint: "Fit to window (⌘0)", width: 40) { [weak self] in self?.zoom(.fit) }
        let zoomControls = row([zoomOut, scale, zoomIn, fit], gap: 0)
        dimensions.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        let resize = EditorButton("Resize…", "arrow.up.left.and.arrow.down.right", width: 80, height: 28) {
            [weak self] in self?.resize()
        }
        resize.font = .systemFont(ofSize: 12, weight: .medium)
        return bar([row([undo, redo], gap: 0), divider(), toolName, guidance, selectionActions, spacer(),
                    zoomControls, divider(), dimensions, resize], height: 38)
    }

    private func footer() -> NSView {
        let copy = ActionButton("Copy", "doc.on.doc", hint: "Copy image (⌘C or Return)") {
            [weak self] in self?.finish("copy")
        }.primary()
        let save = ActionButton("Save As…", "square.and.arrow.down", hint: "Save a flattened PNG or JPEG (⌘S)") {
            [weak self] in self?.finish("save")
        }.glass()
        for button in [save, copy] {
            button.controlSize = .large
            button.setAccessibilityLabel(button.title)
            button.setAccessibilityHelp(button.toolTip)
        }
        return bar([
            EditorButton("Save Project…", "doc.badge.plus", hint: "Save an editable project with the original image") {
                [weak self] in self?.saveProject()
            },
            EditorButton("Recognize Text", "text.viewfinder", hint: "Review text and QR codes before copying") {
                [weak self] in self?.finish("ocr")
            },
            EditorButton("Pin", "pin", hint: "Pin the edited image on screen") { [weak self] in self?.finish("pin") },
            spacer(),
            EditorButton("Done", hint: "Keep edits and return to the preview") { [weak self] in self?.finish("done") },
            save, copy.size(94)
        ], height: 52)
    }

    private func updateGuidance() {
        if let mark = canvas.selectedMark, hoveredTool == nil {
            toolName.stringValue = mark.tool.rawValue
            guidance.stringValue = mark.tool == .text ? "Double-click to edit" : mark.canResize ? "Drag corner to resize" : "Drag to move"
        } else {
            let tool = hoveredTool ?? canvas.tool
            toolName.stringValue = hoveredTool == nil ? tool.rawValue : "\(tool.rawValue) (\(tool.shortcut.uppercased()))"
            guidance.stringValue = tool.guidance
        }
    }

    private func refresh() {
        hoveredTool = nil
        let size = canvas.drawing.output
        dimensions.stringValue = "\(Int(size.width)) × \(Int(size.height)) px"
        undo.isEnabled = canvas.dirty
        redo.isEnabled = canvas.canRedo
        for (tool, button) in tools { button.state = canvas.tool == tool ? .on : .off }
        selectionActions.isHidden = canvas.selected == nil
        if let index = canvas.selected {
            front.isEnabled = index < canvas.drawing.marks.count - 1
            back.isEnabled = index > 0
        }
        updateGuidance()
        updateStyle()
        if lastCrop != canvas.drawing.crop { lastCrop = canvas.drawing.crop; zoom(.fit) }
    }

    private func updateStyle() {
        let mark = canvas.selectedMark
        let tool = mark?.tool ?? canvas.tool
        switch tool {
        case .crop: context.stringValue = "Release to crop · ⌘Z to restore"
        case .cover: context.stringValue = "Opaque black · Flattened on export"
        case .move: context.stringValue = "Double-click text to edit it"
        default: context.stringValue = ""
        }
        context.isHidden = context.stringValue.isEmpty
        palette.isHidden = !context.isHidden
        sizes.isHidden = palette.isHidden || tool == .highlight
        if palette.isHidden { palette.deactivate(); return }
        palette.display(mark?.ink ?? canvas.color)
        if !sizes.isHidden { sizes.display(tool, weight: mark?.width ?? canvas.weight) }
    }

    @objc private func weightChanged() {
        guard let value = sizes.selectedItem?.representedObject as? CGFloat else { return }
        canvas.applyStyle(weight: value)
        panel.makeFirstResponder(canvas)
    }

    private func zoom(_ command: Canvas.Zoom) {
        let viewport = scroll.contentView.bounds, image = canvas.drawing.crop.size
        guard viewport.width > 32, viewport.height > 32 else { return }
        let fit = min((viewport.width - 32)/image.width, (viewport.height - 32)/image.height, 1)
        let minimum = min(fit, 0.1)
        let old = canvas.zoom
        let next: CGFloat
        switch command {
        case .fit: next = fit
        case .actual: next = 1
        case .closer: next = min(6, old * 1.25)
        case .farther: next = max(minimum, old * 0.8)
        }
        fitsWindow = command == .fit
        canvas.updateZoom(next)
        if !fitsWindow {
            // Keep the pixel at the center of a panned viewport under the same point.
            canvas.scroll(CGPoint(x: viewport.midX * next/old - viewport.width/2,
                                  y: viewport.midY * next/old - viewport.height/2))
        }
        zoomOut.isEnabled = next > minimum
        zoomIn.isEnabled = next < 6
        scale.title = Double(next).formatted(.percent.precision(.fractionLength(next < 0.01 ? 1 : 0)))
        scale.setAccessibilityLabel("Zoom \(scale.title), show actual size")
    }

    func windowDidResize(_ notification: Notification) {
        if fitsWindow { zoom(.fit) }
    }

    private func resize() {
        var state = canvas.drawing
        let form = ResizeForm(size: state.output)
        guard alert("Resize image", "Set the output dimensions. Marks stay editable.", ["Resize", "Cancel"], accessory: form) == 0 else { return }
        state.output = form.output
        do { try state.validate(canvas.source); canvas.commit(state) } catch { report(error) }
    }

    private func saveProject() {
        guard alert("Keep editable originals?", "An \(OpenScreenShot.name) project includes the original, even under opaque covers. Use Save As for a flattened image.", ["Continue", "Cancel"]) == 0,
              let url = savePanel("Markup.\(Project.fileExtension)", type: UTType(filenameExtension: Project.fileExtension) ?? .data) else { return }
        do { try Project.save(canvas.source, canvas.drawing).write(to: url, options: .atomic) }
        catch { report(error) }
    }
    func finish(_ action: String) {
        if canvas.drawing.hasCover && action != "ocr" &&
            alert("Apply opaque covers?", "This replaces the local preview and ends this edit. Previously copied images, exported files and editable projects may still contain the original.", ["Apply", "Cancel"]) != 0 { return }
        do {
            let output = try canvas.drawing.render(canvas.source)
            if onCommit?(output, action) == true { closed = true; panel.close() }
        } catch { report(error) }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        closed || !canvas.dirty || alert("Discard these edits?", "Use Done to keep your flattened image.", ["Discard", "Cancel"]) == 0
    }
    func windowWillClose(_ notification: Notification) {
        palette.deactivate()
        onClose?()
    }
}
