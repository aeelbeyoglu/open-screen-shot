import AppKit
import UniformTypeIdentifiers


@MainActor final class Editor: NSObject, NSWindowDelegate {
    let panel = makeWindow("Annotate", width: 940, height: 650)
    let canvas: Canvas
    let capture: Capture?
    let scroll = NSScrollView()
    private let dimensions = label("", size: 12, color: .secondaryLabelColor)
    private let tips = label("", size: 12, color: .secondaryLabelColor)
    private let palette = NSColorWell()
    private let sizes = popup(["Thin","Regular","Bold","Heavy"], index: 1)
    private var tools: [ActionButton] = []
    private var lastCrop = CGRect.zero
    private var closed = false
    var onCommit: ((CGImage, String) -> Bool)?
    var onClose: (() -> Void)?

    init(image: CGImage, state: Drawing? = nil, capture: Capture? = nil) {
        canvas = Canvas(source: image, drawing: state ?? Drawing(image: image))
        self.capture = capture
        super.init()
        panel.delegate = self
        panel.minSize = NSSize(width: 805, height: 410)
        scroll.contentView = CenteredClip()
        scroll.documentView = canvas
        scroll.drawsBackground = true
        scroll.backgroundColor = .underPageBackgroundColor
        scroll.hasHorizontalScroller = true
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        palette.color = .systemRed
        palette.target = self; palette.action = #selector(styleChanged)
        sizes.target = self; sizes.action = #selector(styleChanged)
        sizes.setAccessibilityLabel("Stroke and text size")
        for tool in Tool.allCases {
            let button = ActionButton("", tool.symbol, hint: tool.rawValue) { [weak self] in self?.select(tool) }
            button.setButtonType(.toggle)
            button.size(36, 30)
            tools.append(button)
        }
        let toolbar = row(tools + [spacer(), palette.size(42, 26), sizes, ActionButton("Resize…") { [weak self] in self?.resize() }], gap: 4)
        let editBar = row([
            ActionButton("", "arrow.uturn.backward", hint: "Undo") { [weak self] in self?.canvas.undoEdit() },
            ActionButton("", "arrow.uturn.forward", hint: "Redo") { [weak self] in self?.canvas.redoEdit() },
            tips, spacer(),
            ActionButton("", "minus.magnifyingglass", hint: "Zoom out") { [weak self] in self?.zoom(0.8) },
            ActionButton("Fit") { [weak self] in self?.fit() },
            ActionButton("", "plus.magnifyingglass", hint: "Zoom in") { [weak self] in self?.zoom(1.25) },
            dimensions
        ])
        let buttons = row([
            ActionButton("Save project…", "doc.badge.plus") { [weak self] in self?.saveProject() },
            ActionButton("Copy text", "text.viewfinder") { [weak self] in self?.finish("ocr") },
            spacer(),
            ActionButton("Pin", "pin") { [weak self] in self?.finish("pin") },
            ActionButton("Save as…", "square.and.arrow.down") { [weak self] in self?.finish("save") },
            ActionButton("Copy", "doc.on.doc") { [weak self] in self?.finish("copy") }.primary(),
            ActionButton("Done") { [weak self] in self?.finish("done") }
        ])
        let organize = row(["Duplicate", "Front", "Back", "Delete"].map { name in
            ActionButton(name) { [weak self] in self?.canvas.editSelected(name) }
        } + [spacer()])
        organize.identifier = .init("organize")
        organize.isHidden = true
        panelBody([toolbar, organize, scroll, editBar, buttons], in: panel.contentView!, margin: 14, gap: 9)
        canvas.changed = { [weak self] in self?.refresh() }
        canvas.command = { [weak self] in self?.finish($0) }
        select(.arrow)
        panel.contentView?.layoutSubtreeIfNeeded()
        refresh()
    }

    func show() {
        panel.present()
        panel.makeFirstResponder(canvas)
        fit()
    }

    private func select(_ tool: Tool) {
        canvas.tool = tool
        for (b, t) in zip(tools, Tool.allCases) { b.state = tool == t ? .on : .off }
        (panel.contentView?.subviews.first as? NSStackView)?.arrangedSubviews.first(where: { $0.identifier?.rawValue == "organize" })?.isHidden = tool != .move
        switch tool {
        case .move: tips.stringValue = "Drag to move • Bottom right to resize • Double-click text to edit"
        case .cover: tips.stringValue = "Opaque cover • External copies are flattened"
        case .crop: tips.stringValue = "Drag the area to keep • Undo to restore"
        case .step, .text: tips.stringValue = "Click to place a \(tool.rawValue.lowercased())"
        default: tips.stringValue = "\(tool.rawValue) • Drag to draw"
        }
        panel.makeFirstResponder(canvas)
    }

    @objc private func styleChanged() {
        canvas.color = palette.color
        canvas.weight = [2, 5, 8, 12][sizes.indexOfSelectedItem]
        canvas.editSelected("Style")
    }
    private func refresh() {
        let size = canvas.drawing.output
        dimensions.stringValue = "\(Int(size.width)) × \(Int(size.height)) px"
        if lastCrop != canvas.drawing.crop { lastCrop = canvas.drawing.crop; fit() }
    }
    private func zoom(_ by: CGFloat) { canvas.updateZoom(canvas.zoom * by) }
    private func fit() {
        let viewport = scroll.contentSize, image = canvas.drawing.crop.size
        canvas.updateZoom(min((viewport.width - 20)/image.width, (viewport.height - 20)/image.height, 1))
    }

    private func resize() {
        var state = canvas.drawing
        let w = NSTextField(string: String(Int(state.output.width)))
        let h = NSTextField(string: String(Int(state.output.height)))
        let ratio = checkbox("Keep proportions using width", true)
        let unit = popup(["Pixels","Percent"])
        let form = column([row([w.size(78), label("×"), h.size(78), unit]), ratio])
        form.frame.size = form.fittingSize
        guard alert("Output size", "Resize the final image. Marks stay editable.", ["Apply","Cancel"], accessory: form) == 0 else { return }
        var x = w.doubleValue, y = h.doubleValue
        if unit.indexOfSelectedItem == 1 { x *= state.output.width / 100; y *= state.output.height / 100 }
        if ratio.state == .on { y = x * state.output.height / state.output.width }
        state.output = CGSize(width: x.rounded(), height: y.rounded())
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
    func windowWillClose(_ notification: Notification) { onClose?() }
}
