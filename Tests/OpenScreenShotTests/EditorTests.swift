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

@MainActor private func key(_ text: String, in window: NSWindow, code: UInt16 = 0,
                            flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
    try #require(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                  windowNumber: window.windowNumber, context: nil, characters: text,
                                  charactersIgnoringModifiers: text, isARepeat: false, keyCode: code))
}

extension OpenScreenShotTests {
    @Test @MainActor func editorControlSurfaces() throws {
        let editor = Editor(image: try editorImage())
        let view = try #require(editor.panel.contentView)
        view.layoutSubtreeIfNeeded()
        let actions = controls(ActionButton.self, in: view)
        let copy = try #require(actions.first { $0.title == "Copy" })
        let save = try #require(actions.first { $0.title == "Save As…" })
        #expect(copy.keyEquivalent == "\r")
        #expect(save.keyEquivalent.isEmpty)
        #expect(!copy.frame.intersects(save.frame))
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            let groups = controls(NSGlassEffectView.self, in: view)
            let toolbar = try #require(controls(NSGlassEffectContainerView.self, in: view).first)
            let toolGroups = groups.filter { $0.isDescendant(of: toolbar) }
            #expect(toolGroups.count == 2)
            #expect(toolGroups.allSatisfy { $0.bounds.height == 40 && $0.contentView != nil })
            #expect(!editor.canvas.isDescendant(of: toolbar))
            #expect(copy.bezelStyle == .glass && save.bezelStyle == .glass)
            return
        }
        #endif
        #expect(copy.bezelStyle == .rounded && save.bezelStyle == .rounded)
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
            for width in [CGFloat(805), 940] {
                host.setContentSize(.init(width: width, height: width == 805 ? 410 : 680))
                view.layoutSubtreeIfNeeded()
                let frame = editor.scroll.frame
                let bounds = canvas.frame
                for tool in Tool.allCases {
                    canvas.keyDown(with: try key(tool.shortcut, in: host))
                    view.layoutSubtreeIfNeeded()
                    #expect(canvas.tool == tool)
                    #expect(view.bounds.width == width)
                    #expect(editor.scroll.frame == frame)
                    #expect(canvas.frame == bounds)
                    let buttons = controls(EditorButton.self, in: view)
                    let active = buttons.filter { $0.swatch == nil && $0.state == .on }
                    #expect(active.count == 1)
                    #expect(active.first?.toolTip?.hasPrefix(tool.rawValue) == true)
                    let hasInk = ![.crop, .cover, .move].contains(tool)
                    #expect(buttons.contains { $0.swatch != nil } == hasInk)
                    #expect(controls(MarkSizePicker.self, in: view).count == (hasInk && tool != .highlight ? 1 : 0))
                    for button in buttons {
                        #expect(button.frame.width >= 28 && button.frame.height >= 28)
                        #expect(view.bounds.contains(button.convert(button.bounds, to: view)))
                        #expect(button.accessibilityLabel()?.isEmpty == false)
                        #expect(button.image != nil || button.swatch != nil || !button.title.isEmpty)
                    }
                }
            }
        }
        #expect(!canvas.dirty)
    }

    @Test @MainActor func editorSelectionStyleAndHistory() throws {
        let image = try editorImage()
        var drawing = Drawing(image: image)
        let mark = Mark(tool: .box, points: [CGPoint(x: 100, y: 100), CGPoint(x: 600, y: 500)],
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
        let undo = try button("Undo"), redo = try button("Redo")
        #expect(!undo.isEnabled && !redo.isEnabled)
        try button("Select (").performClick(nil)
        let p = canvas.convert(CGPoint(x: 100 * canvas.zoom, y: 100 * canvas.zoom), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: 0,
                windowNumber: host.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            if type == .leftMouseDown { canvas.mouseDown(with: event) } else { canvas.mouseUp(with: event) }
        }
        view.layoutSubtreeIfNeeded()
        #expect(editor.scroll.frame == stage)
        #expect(canvas.selectedMark == mark)
        #expect(try !button("Bring to front").isEnabled)
        #expect(try !button("Send to back").isEnabled)
        let picker = try #require(controls(MarkSizePicker.self, in: view).first)
        #expect(picker.selectedItem?.representedObject as? CGFloat == 3.25)
        try button("Green").performClick(nil)
        let recolored = try #require(canvas.selectedMark)
        #expect(recolored.color != mark.color && recolored.width == mark.width)
        #expect(undo.isEnabled && !redo.isEnabled)
        picker.selectItem(at: try #require(picker.itemArray.firstIndex { $0.representedObject as? CGFloat == 8 }))
        #expect(picker.sendAction(picker.action, to: picker.target))
        #expect(canvas.selectedMark?.width == 8)
        #expect(picker.numberOfItems == 4)
        #expect(picker.selectedItem?.representedObject as? CGFloat == 8)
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
        #expect(canvas.weight == 5 && canvas.color == NSColor.annotationRed)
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
        #expect(abs(canvas.zoom - initial) < 0.001)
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
