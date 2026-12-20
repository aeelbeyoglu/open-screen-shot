import AppKit
import Testing

@testable import OpenScreenShot

@MainActor private func editorImage() throws -> CGImage {
    _ = NSApplication.shared
    let bitmap = try Raster.bitmap(1600, 1000)
    return try #require(bitmap.makeImage())
}

@MainActor private func controls<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
    if view.isHidden { return [] }
    if let match = view as? T { return [match] }
    return view.subviews.flatMap { controls(type, in: $0) }
}

@MainActor private func key(
    _ text: String, in window: NSWindow, code: UInt16 = 0,
    flags: NSEvent.ModifierFlags = []
) throws -> NSEvent {
    try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: text,
            charactersIgnoringModifiers: text, isARepeat: false, keyCode: code))
}

extension OpenScreenShotTests {
    @Test @MainActor func editorControlSurfaces() throws {
        let editor = Editor(image: try editorImage())
        let view = try #require(editor.panel.contentView)
        editor.panel.setContentSize(CGSize(width: 990, height: 818))
        view.layoutSubtreeIfNeeded()
        let buttons = controls(EditorButton.self, in: view)
        let strip = try #require(controls(ToolStrip.self, in: view).first)
        #expect(strip.subviews.compactMap { ($0 as? EditorButton)?.glyph } == Tool.toolbar)
        #expect(editor.panel.titleVisibility == .hidden)
        #expect(editor.panel.styleMask.contains(.fullSizeContentView))
        #expect(strip.convert(strip.bounds, to: view) == CGRect(x: 228, y: 780, width: 432, height: 24))
        #expect(editor.scroll.frame.height == 715)
        #expect(editor.canvas.color == .annotationBlue)
        let drag = try #require(buttons.compactMap { $0 as? ExportGrip }.first)
        #expect(drag.frame.midX == 495)
        #expect(drag.frame.size == CGSize(width: 115, height: 31))
        for hint in [
            "Save a flattened", "Keep edits", "Recognize Text", "Copy to clipboard", "Share", "Pin to the screen",
            "Save Project",
        ] {
            #expect(buttons.contains { $0.toolTip?.hasPrefix(hint) == true })
        }
        var actions: [String] = []
        editor.onCommit = { _, action in
            actions.append(action)
            return false
        }
        for hint in ["Copy to clipboard", "Save a flattened", "Recognize Text", "Pin to the screen", "Keep edits"] {
            let button = try #require(buttons.first { $0.toolTip?.hasPrefix(hint) == true })
            button.performClick(nil)
        }
        #expect(actions == ["copy", "save", "ocr", "pin", "done"])
    }

    @Test @MainActor func editorToolLayoutAndKeys() throws {
        let editor = Editor(image: try editorImage())
        let host = editor.panel
        let view = try #require(host.contentView)
        let canvas = editor.canvas
        #expect(Set(Tool.allCases.map(\.shortcut)).count == Tool.allCases.count)
        #expect(canvas.tool == .arrow)
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            host.appearance = NSAppearance(named: appearance)
            for width in [CGFloat(805), 870, 940, 978, 990] {
                host.setContentSize(.init(width: width, height: width == 805 ? 410 : 680))
                view.layoutSubtreeIfNeeded()
                let frame = editor.scroll.frame
                let bounds = canvas.frame
                for tool in Tool.allCases where tool != .image {
                    canvas.keyDown(with: try key(tool.shortcut, in: host))
                    view.layoutSubtreeIfNeeded()
                    #expect(canvas.tool == tool)
                    #expect(view.bounds.width == width)
                    #expect(editor.scroll.frame == frame)
                    #expect(canvas.frame == bounds)
                    let buttons = controls(EditorButton.self, in: view)
                    let active = buttons.filter { $0.state == .on }
                    #expect(active.count == 1)
                    if tool != .crop {
                        #expect(active.first?.glyph == tool.group)
                        #expect(editor.tint.isHidden == !tool.usesInk)
                        #expect(editor.weight.isHidden == !tool.usesWeight)
                        #expect(editor.intensity.isHidden == ![.pixelate, .blur, .spotlight].contains(tool))
                    }
                    var areas: [CGRect] = []
                    for button in buttons {
                        let rect = button.convert(button.bounds, to: view)
                        #expect(button.frame.width >= 26 && button.frame.height >= 24)
                        #expect(view.bounds.contains(rect))
                        #expect(
                            !areas.contains { $0.intersects(rect) },
                            "\(tool) at \(width) pt overlaps \(button.toolTip ?? "")")
                        areas.append(rect)
                        #expect(button.accessibilityLabel()?.isEmpty == false)
                        #expect(
                            button.image != nil || button.glyph != nil || button.swatch != nil || button.strokeWidth != nil
                                || !button.title.isEmpty)
                    }
                    if !editor.intensity.isHidden {
                        let slider = editor.intensity.convert(editor.intensity.bounds, to: view)
                        #expect(!areas.contains { $0.intersects(slider) })
                    }
                    if tool == .crop { canvas.endCrop(apply: false) }
                }
            }
        }
        #expect(!canvas.dirty)
    }

    @Test @MainActor func editorSelectionStyleAndHistory() throws {
        let image = try editorImage()
        var drawing = Drawing(image: image)
        let mark = Mark(
            tool: .box, points: [CGPoint(x: 100, y: 100), CGPoint(x: 600, y: 500)],
            color: [0.2, 0.3, 0.8], width: 3.25)
        drawing.marks = [mark]
        let editor = Editor(image: image, state: drawing)
        let host = editor.panel
        let canvas = editor.canvas
        let view = try #require(host.contentView)
        host.setContentSize(.init(width: 805, height: 410))
        view.layoutSubtreeIfNeeded()
        let stage = editor.scroll.frame
        func button(_ name: String) throws -> EditorButton {
            try #require(controls(EditorButton.self, in: view).first { $0.toolTip?.hasPrefix(name) == true })
        }
        #expect(!canvas.canUndo && !canvas.canRedo)
        try button("Select (").performClick(nil)
        let p = canvas.convert(CGPoint(x: 100 * canvas.zoom, y: 100 * canvas.zoom), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(
                NSEvent.mouseEvent(
                    with: type, location: p, modifierFlags: [], timestamp: 0,
                    windowNumber: host.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            if type == .leftMouseDown { canvas.mouseDown(with: event) } else { canvas.mouseUp(with: event) }
        }
        view.layoutSubtreeIfNeeded()
        #expect(editor.scroll.frame == stage)
        #expect(canvas.selectedMark == mark)
        #expect(editor.weight.strokeWidth == 3.25)
        let green = try #require(controls(EditorButton.self, in: editor.palette).first { $0.toolTip == "Green" })
        green.performClick(nil)
        let recolored = try #require(canvas.selectedMark)
        #expect(recolored.color != mark.color && recolored.width == mark.width)
        let undo = try button("Undo"), redo = try button("Redo")
        #expect(undo.isEnabled && !redo.isEnabled)
        canvas.applyStyle(weight: 8)
        #expect(canvas.selectedMark?.width == 8)
        #expect(editor.weight.strokeWidth == 8)
        #expect(canvas.selectedMark?.color == recolored.color)
        canvas.keyDown(with: try key("", in: host, code: 124, flags: .shift))
        #expect(canvas.selectedMark?.box.minX == 110)
        undo.performClick(nil)
        #expect(canvas.selected == nil && redo.isEnabled)
        #expect(canvas.drawing.marks.first?.box.minX == 100)
        redo.performClick(nil)
        #expect(canvas.drawing.marks.first?.box.minX == 110)
        #expect(!redo.isEnabled)
        canvas.tool = .cover
        canvas.applyStyle(color: .white, weight: 12)
        #expect(canvas.weight == 5 && canvas.color == NSColor.annotationBlue)
        #expect(editor.scroll.frame == stage)
    }
    @Test @MainActor func editorZoomAndExport() throws {
        let editor = Editor(image: try editorImage())
        let host = editor.panel
        let view = try #require(host.contentView)
        let canvas = editor.canvas
        func command(_ text: String) throws {
            let event = try key(text, in: host, flags: .command)
            #expect(canvas.performKeyEquivalent(with: event))
            view.layoutSubtreeIfNeeded()
        }
        let initial = canvas.zoom
        host.setContentSize(.init(width: 805, height: 410))
        view.layoutSubtreeIfNeeded()
        #expect(canvas.zoom < initial)
        #expect(canvas.frame.height <= editor.scroll.contentSize.height)
        try command("1")
        #expect(canvas.zoom == 1)
        canvas.scroll(CGPoint(x: 160, y: 190))
        let before = editor.scroll.contentView.bounds
        try command("+")
        let after = editor.scroll.contentView.bounds
        #expect(abs(before.midX - after.midX / canvas.zoom) <= 1)
        #expect(abs(before.midY - after.midY / canvas.zoom) <= 1)
        host.setContentSize(.init(width: 940, height: 680))
        view.layoutSubtreeIfNeeded()
        #expect(canvas.zoom == 1.25)
        try command("-")
        #expect(canvas.zoom == 1)
        try command("0")
        #expect(
            abs(
                canvas.zoom
                    - min((editor.scroll.contentSize.width - 32) / 1600, (editor.scroll.contentSize.height - 32) / 1000))
                < 0.001)
        var sent: [String] = []
        editor.onCommit = { image, action in
            #expect(image.width == 1600 && image.height == 1000)
            sent.append(action)
            return false
        }
        try command("c")
        try command("s")
        #expect(sent == ["copy", "save"])
        #expect(!canvas.dirty)
    }

    @Test @MainActor func editorResizeUnitsAndAspect() throws {
        _ = NSApplication.shared
        let form = ResizeForm(size: CGSize(width: 1122, height: 690))
        func change(_ field: NSTextField, to text: String) {
            field.stringValue = text
            form.controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: field))
        }
        form.unit.selectItem(at: 1)
        #expect(form.unit.sendAction(form.unit.action, to: form.unit.target))
        #expect(form.widthField.doubleValue == 100 && form.heightField.doubleValue == 100)
        change(form.heightField, to: "50")
        #expect(form.output == CGSize(width: 561, height: 345))
        #expect(form.widthField.doubleValue == 50)
        form.unit.selectItem(at: 0)
        #expect(form.unit.sendAction(form.unit.action, to: form.unit.target))
        #expect(form.widthField.doubleValue == 561 && form.heightField.doubleValue == 345)
        form.locked.state = .off
        change(form.widthField, to: "680")
        #expect(form.output == CGSize(width: 680, height: 345))
    }
}
