import AppKit
import UniformTypeIdentifiers

@MainActor final class Editor: NSObject, NSWindowDelegate {
    let panel = makeWindow("Annotate", width: 990, height: 818)
    let canvas: Canvas
    let capture: Capture?
    let scroll = EditorScrollView()
    let palette = InkPalette()
    let colors = NSPopover()
    let tint = EditorButton("", hint: "Color")
    let weight = EditorButton("", hint: "Thickness")
    let options = EditorButton("", hint: "Style")
    private let inkLock = EditorButton("", "lock.fill", hint: "Unlock canvas")
    let intensity = NSSlider(value: 14, minValue: 2, maxValue: 48, target: nil, action: nil)
    private let header = EditorBar()
    private let footer = EditorBar()
    private let strip = ToolStrip()
    private let side = BackgroundPanel()
    private let cropBar = CropBar()
    private var tools: [Tool: EditorButton] = [:]
    private let crop = EditorButton("", "crop", hint: "Crop & Resize (K)")
    private let add = EditorButton("", "photo.badge.plus", hint: "Add screenshot (I)")
    private let background = EditorButton("", "photo.on.rectangle", hint: "Add background (B)")
    private let save = EditorButton("Save as...", hint: "Save a flattened PNG or JPEG (⌘S)")
    private let done = EditorButton("Done", hint: "Keep edits and return to the preview")
    private let undo = EditorButton("", "arrow.uturn.backward", hint: "Undo (⌘Z)")
    private let redo = EditorButton("", "arrow.uturn.forward", hint: "Redo (⇧⌘Z)")
    private let scale = EditorButton("100%", hint: "Zoom and resize")
    private let drag = ExportGrip("Drag Me", hint: "Drag the flattened PNG to another app or Finder")
    private let ocr = EditorButton("", "text.viewfinder", hint: "Recognize Text")
    private let share = EditorButton("", "square.and.arrow.up", hint: "Share")
    private let pin = EditorButton("", "pin.fill", hint: "Pin to the screen")
    private let copy = EditorButton("", "doc.on.doc.fill", hint: "Copy to clipboard (⌘C or Return)")
    private let project = EditorButton("", "tray.and.arrow.up.fill", hint: "Save Project… (⇧⌘S)")
    private let snap = checkbox("Snap to edges", true)
    private let snapHelp = label("Hold Command ⌘ to disable snapping.", size: 11, color: .secondaryLabelColor)
    private let selection = EditorButton("", "ellipsis", hint: "Selected mark actions")
    private var lastBounds = CGRect.zero
    private var inspectorBeforeCrop: NSControl.StateValue?
    private var fitsWindow = true
    private var closed = false
    var onCommit: ((CGImage, String) -> Bool)?
    var onClose: (() -> Void)?
    var onCapture: (() -> Void)?

    init(image: CGImage, state: Drawing? = nil, capture: Capture? = nil) {
        canvas = Canvas(source: image, drawing: state ?? Drawing(image: image))
        self.capture = capture
        super.init()
        panel.styleMask.insert(.fullSizeContentView)
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.titlebarSeparatorStyle = .none
        panel.minSize = NSSize(width: 805, height: 410)
        let visible = panel.screen?.visibleFrame.size ?? CGSize(width: 990, height: 818)
        panel.setContentSize(CGSize(width: min(990, visible.width), height: min(818, visible.height)))
        panel.center()
        panel.backgroundColor = .editorBar
        scroll.contentView = CenteredClip()
        scroll.documentView = canvas
        scroll.drawsBackground = true
        scroll.backgroundColor = .editorWorkspace
        scroll.hasHorizontalScroller = true
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        buildHeader()
        buildFooter()
        side.isHidden = true
        side.onChange = { [weak self] value in self?.changeBackground(value) }
        let workspace = row([side.size(250), scroll], gap: 0)
        for child in [side as NSView, scroll] {
            child.heightAnchor.constraint(equalTo: workspace.heightAnchor).isActive = true
        }
        panelBody([header.size(nil, 52), workspace, footer.size(nil, 51)], in: panel.contentView!, margin: 0, gap: 0)
        canvas.changed = { [weak self] in self?.refresh() }
        canvas.command = { [weak self] in self?.handle($0) }
        canvas.zoomCommand = { [weak self] in self?.zoom($0) }
        panel.initialFirstResponder = canvas
        panel.delegate = self
        panel.contentView?.layoutSubtreeIfNeeded()
        refresh()
    }

    func show() {
        panel.present()
        panel.makeFirstResponder(canvas)
        zoom(.fit)
    }

    private func buildHeader() {
        // Place the system's window buttons on the same baseline as the tools.
        for (i, kind) in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].enumerated() {
            guard let button = NSWindow.standardWindowButton(kind, for: panel.styleMask) else { continue }
            panel.standardWindowButton(kind)?.isHidden = true
            button.target = panel
            button.action =
                [
                    #selector(NSWindow.performClose(_:)), #selector(NSWindow.performMiniaturize(_:)),
                    #selector(NSWindow.performZoom(_:)),
                ][i]
            button.setFrameOrigin(CGPoint(x: 26 + CGFloat(i) * 23 - button.frame.width / 2, y: 26 - button.frame.height / 2))
            header.addSubview(button)
        }
        for tool in Tool.toolbar {
            let button = EditorButton(
                "", tool.symbol, hint: "\(tool.rawValue) (\(tool.shortcut.uppercased())) · \(tool.guidance)"
            ) { [weak self] in
                guard let self else { return }
                self.panel.makeFirstResponder(self.canvas)
                self.canvas.tool = tool
                self.refresh()
            }
            button.face = .tool
            button.glyph = tool
            button.setButtonType(.toggle)
            tools[tool] = button
            strip.addSubview(button)
        }
        crop.invoke = { [weak self] in
            self?.canvas.tool = .crop
            self?.focusCanvas()
        }
        add.invoke = { [weak self] in self?.addMenu() }
        background.invoke = { [weak self] in self?.toggleBackground() }
        crop.symbolSize = 16
        add.symbolSize = 14
        background.symbolSize = 14
        background.image = icon("photo", "Add background", 14)
        background.glyph = .image
        crop.glyph = .crop
        save.invoke = { [weak self] in self?.finish("save") }
        done.invoke = { [weak self] in self?.finish("done") }
        done.face = .primary
        inkLock.invoke = { [weak self] in
            self?.scroll.inkLocked.toggle()
            self?.refresh()
            self?.focusCanvas()
        }
        configureStyles()
        cropBar.bind(canvas, resize: { [weak self] in self?.resize() })
        for v in [crop, add, background, strip, tint, weight, inkLock, options, intensity, save, done, cropBar] as [NSView] {
            header.addSubview(v)
        }
        header.arrange = { [weak self] in self?.layoutHeader($0) }
    }

    private func layoutHeader(_ w: CGFloat) {
        let compact = w < 978
        let small = w < 870
        let tile: CGFloat = small ? 27 : compact ? 31 : 36
        let gap: CGFloat = compact ? 4 : 6
        let start: CGFloat = compact ? 88 : 96
        crop.frame = CGRect(x: start, y: 13, width: tile, height: 26)
        cropBar.frame = CGRect(x: crop.frame.maxX + gap, y: 0, width: w - crop.frame.maxX - gap - 13, height: 52)
        if canvas.isCropping { return }
        add.frame = crop.frame.offsetBy(dx: tile + gap, dy: 0)
        background.frame = add.frame.offsetBy(dx: tile + gap, dy: 0)
        strip.frame = CGRect(x: background.frame.maxX + gap * 2, y: 14, width: 12 * tile, height: 24)
        strip.needsLayout = true
        var x = strip.frame.maxX + gap * 2 - 1
        let inkWidth = min(40, floor((w - 151 - x) / 4) - gap)
        for view in [tint, weight, inkLock, options, intensity] as [NSView] where !view.isHidden {
            let width: CGFloat
            if !inkLock.isHidden {
                width = inkWidth
            } else if view === intensity {
                width = small ? 80 : 102
            } else if view === weight && !weight.title.isEmpty {
                width = small ? 52 : 56
            } else {
                width = compact ? 35 : 40
            }
            view.frame = CGRect(x: x, y: 13, width: width, height: 26)
            x += width + gap
        }
        done.frame = CGRect(x: w - 64, y: 13, width: 51, height: 26)
        save.frame = CGRect(x: done.frame.minX - 87, y: 13, width: 77, height: 26)
    }

    private func buildFooter() {
        footer.footer = true
        scale.dropdown = true
        scale.invoke = { [weak self] in self?.zoomMenu() }
        undo.invoke = { [weak self] in
            self?.canvas.undoEdit()
            self?.focusCanvas()
        }
        redo.invoke = { [weak self] in
            self?.canvas.redoEdit()
            self?.focusCanvas()
        }
        selection.invoke = { [weak self] in self?.selectionMenu() }
        snap.target = self
        snap.action = #selector(snapChanged)
        drag.face = .grip
        drag.font = .systemFont(ofSize: 12, weight: .medium)
        drag.render = { [weak self] in
            guard let self else { throw Notice("The editor is closed.") }
            self.canvas.endTyping()
            return try self.canvas.drawing.render(self.canvas.source)
        }
        ocr.invoke = { [weak self] in self?.finish("ocr") }
        pin.symbolAngle = 45
        pin.invoke = { [weak self] in self?.finish("pin") }
        copy.invoke = { [weak self] in self?.finish("copy") }
        share.invoke = { [weak self] in self?.shareImage() }
        project.invoke = { [weak self] in self?.saveProject() }
        for v in [scale, undo, redo, selection, drag, ocr, share, pin, copy, project, snap, snapHelp] as [NSView] {
            footer.addSubview(v)
        }
        footer.arrange = { [weak self] width in
            guard let self else { return }
            self.scale.frame = CGRect(x: 13, y: 13, width: 70, height: 26)
            self.snap.frame = CGRect(x: 98, y: 13, width: 114, height: 26)
            self.snapHelp.frame = CGRect(x: 219, y: 17, width: 300, height: 18)
            for (i, button) in [self.undo, self.redo, self.selection].enumerated() {
                button.frame = CGRect(x: 89 + CGFloat(i) * 42, y: 13, width: 36, height: 26)
            }
            self.drag.frame = CGRect(x: (width - 115) / 2, y: 10.5, width: 115, height: 31)
            for (i, button) in [self.ocr, self.share, self.pin, self.copy, self.project].enumerated() {
                button.frame = CGRect(x: width - 217 + CGFloat(i) * 42, y: 13, width: 36, height: 26)
            }
        }
    }

    @objc private func snapChanged() {
        canvas.snap = snap.state == .on
        focusCanvas()
    }
    func focusCanvas() { panel.makeFirstResponder(canvas) }

    private func refresh() {
        let cropping = canvas.isCropping
        for view in [add, background, strip, save, done, drag, ocr, share, pin, copy, project] as [NSView] {
            view.isHidden = cropping
        }
        for view in [snap, snapHelp, cropBar] as [NSView] { view.isHidden = !cropping }
        crop.state = cropping ? .on : .off
        undo.isEnabled = canvas.canUndo
        redo.isEnabled = canvas.canRedo
        undo.isHidden = cropping || !(canvas.canUndo || canvas.canRedo)
        redo.isHidden = undo.isHidden
        selection.isHidden = cropping || canvas.selected == nil
        if cropping { cropBar.refresh() }
        inkLock.isHidden = !canvas.tool.freehand
        if !inkLock.isHidden {
            let title = scroll.inkLocked ? "Unlock canvas" : "Lock canvas"
            inkLock.image = icon(scroll.inkLocked ? "lock.fill" : "lock.open.fill", title)
            inkLock.toolTip = title
            inkLock.setAccessibilityLabel(title)
            inkLock.setAccessibilityHelp("Prevent scrolling while drawing. Hold Space to pan.")
        }
        for (tool, button) in tools { button.state = canvas.tool.group == tool ? .on : .off }
        updateStyle()
        header.needsLayout = true
        if cropping && inspectorBeforeCrop == nil {
            inspectorBeforeCrop = background.state
        } else if !cropping, let previous = inspectorBeforeCrop {
            background.state = previous
            inspectorBeforeCrop = nil
        }
        let hideInspector = background.state != .on
        if side.isHidden != hideInspector {
            side.isHidden = hideInspector
            panel.contentView?.layoutSubtreeIfNeeded()
            if fitsWindow { zoom(.fit) }
        }
        side.display(canvas.drawing.background)
        let area = canvas.drawing.bounds
        if lastBounds != area {
            lastBounds = area
            zoom(.fit)
        }
        let output = canvas.pendingOutput
        scale.toolTip = "Zoom · \(Int(output.width)) × \(Int(output.height)) px · Resize… (⌘R)"
    }

    private func handle(_ action: String) {
        switch action {
        case "resize": resize()
        case "insert": insertImage()
        case "background": toggleBackground()
        case "project": saveProject()
        default: finish(action)
        }
    }

    private func toggleBackground() {
        focusCanvas()
        background.state = side.isHidden ? .on : .off
        refresh()
    }
    private func changeBackground(_ value: Backdrop?) {
        do {
            try canvas.setBackground(value)
        } catch {
            side.display(canvas.drawing.background)
            report(error)
        }
    }
    private func addMenu() {
        let menu = NSMenu()
        if let onCapture { menu.addItem(MenuAction("Capture Area…", "viewfinder", action: onCapture)) }
        menu.addItem(MenuAction("Choose Image…", "photo") { [weak self] in self?.insertImage() })
        menu.addItem(
            MenuAction("Paste Image", "doc.on.clipboard") { [weak self] in
                if self?.canvas.pasteImage(from: .general) == false { NSSound.beep() }
            })
        showMenu(menu, from: add)
    }
    private func insertImage() {
        focusCanvas()
        let p = NSOpenPanel()
        p.title = "Add screenshot"
        p.allowedContentTypes = [.png, .jpeg, .heic, .tiff, .webP]
        p.canChooseDirectories = false
        guard p.runModal() == .OK, let url = p.url else { return }
        do { try canvas.insert(Raster.read(url)) } catch { report(error) }
    }

    private func selectionMenu() {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for (name, key) in [
            ("Duplicate", "Duplicate"), ("Bring to front", "Front"), ("Send to back", "Back"), ("Delete", "Delete"),
        ] {
            let item = MenuAction(name) { [weak self] in self?.canvas.editSelected(key) }
            if let index = canvas.selected {
                if key == "Back" { item.isEnabled = index > 0 }
                if key == "Front" { item.isEnabled = index < canvas.drawing.marks.count - 1 }
            }
            menu.addItem(item)
        }
        showMenu(menu, from: selection)
    }
    func showMenu(_ menu: NSMenu, from button: NSView) {
        menu.popUp(positioning: nil, at: CGPoint(x: 0, y: button.bounds.height + 4), in: button)
        focusCanvas()
    }
    private func zoomMenu() {
        let menu = NSMenu()
        func add(_ name: String, _ command: Canvas.Zoom) {
            let item = MenuAction(name) { [weak self] in self?.zoom(command) }
            if command == .fit && fitsWindow || !fitsWindow && command == .factor(canvas.zoom) { item.state = .on }
            menu.addItem(item)
        }
        add("Fit to Window   ⌘0", .fit)
        add("Zoom In   ⌘+", .closer)
        add("Zoom Out   ⌘−", .farther)
        menu.addItem(.separator())
        for value in [25, 50, 75, 100, 125, 150, 200, 300, 400, 600] {
            add("\(value)%" + (value == 100 ? "   ⌘1" : ""), .factor(CGFloat(value) / 100))
        }
        menu.addItem(.separator())
        let size = canvas.pendingOutput
        menu.addItem(MenuAction("Resize…  \(Int(size.width)) × \(Int(size.height)) px") { [weak self] in self?.resize() })
        showMenu(menu, from: scale)
    }

    private func zoom(_ command: Canvas.Zoom) {
        let viewport = scroll.contentView.bounds, image = canvas.drawing.bounds.size
        guard viewport.width > 32, viewport.height > 32 else { return }
        let fit = min((viewport.width - 32) / image.width, (viewport.height - 32) / image.height, 1)
        let minimum = min(fit, 0.1)
        let old = canvas.zoom
        let next: CGFloat
        switch command {
        case .fit: next = fit
        case .actual: next = 1
        case .closer: next = min(6, old * 1.25)
        case .farther: next = max(minimum, old * 0.8)
        case .factor(let value): next = value
        }
        fitsWindow = command == .fit
        canvas.updateZoom(next)
        if fitsWindow {
            canvas.scroll(
                CGPoint(x: (canvas.frame.width - viewport.width) / 2, y: (canvas.frame.height - viewport.height) / 2))
        } else {
            canvas.scroll(
                CGPoint(
                    x: viewport.midX * next / old - viewport.width / 2,
                    y: viewport.midY * next / old - viewport.height / 2))
        }
        scale.title = String(format: next < 0.01 ? "%.1f%%" : "%.0f%%", Double(next * 100))
        scale.setAccessibilityLabel("Zoom \(scale.title)")
    }

    func windowDidResize(_ notification: Notification) {
        if fitsWindow { zoom(.fit) }
    }

    func windowDidResignKey(_ notification: Notification) { canvas.endPan() }

    private func resize() {
        focusCanvas()
        let form = ResizeForm(size: canvas.pendingOutput)
        guard
            alert("Resize image", "Set the output dimensions. Marks stay editable.", ["Resize", "Cancel"], accessory: form)
                == 0
        else { return }
        do { try canvas.resize(to: form.output) } catch { report(error) }
    }
    private func shareImage() {
        focusCanvas()
        do {
            let image = try canvas.drawing.render(canvas.source)
            let picker = NSSharingServicePicker(items: [image.displayImage])
            picker.show(relativeTo: share.bounds, of: share, preferredEdge: .minY)
        } catch { report(error) }
    }
    private func saveProject() {
        focusCanvas()
        guard
            alert(
                "Keep editable originals?",
                "An \(OpenScreenShot.name) project includes the original and added images, even under opaque covers. Use Save as for a flattened image.",
                ["Continue", "Cancel"]) == 0,
            let url = savePanel(
                "Markup.\(Project.fileExtension)", type: UTType(filenameExtension: Project.fileExtension) ?? .data)
        else { return }
        do { try Project.save(canvas.source, canvas.drawing).write(to: url, options: .atomic) } catch { report(error) }
    }
    func finish(_ action: String) {
        canvas.endTyping()
        guard !canvas.isCropping else { return }
        if canvas.drawing.hasCover && action != "ocr"
            && alert(
                "Apply opaque covers?",
                "This replaces the local preview and ends this edit. Previously copied images, exported files and editable projects may still contain the original.",
                ["Apply", "Cancel"]) != 0
        {
            return
        }
        do {
            let output = try canvas.drawing.render(canvas.source)
            if onCommit?(output, action) == true {
                closed = true
                panel.close()
            }
        } catch { report(error) }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        closed || !canvas.dirty
            || alert("Discard these edits?", "Use Done to keep your flattened image.", ["Discard", "Cancel"]) == 0
    }
    func windowWillClose(_ notification: Notification) {
        colors.close()
        palette.deactivate()
        onClose?()
    }
}
