import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorWorkflowBackgroundInspector() throws {
        _ = NSApplication.shared
        let source = try fixture()
        let editor = Editor(image: source)
        let canvas = editor.canvas
        canvas.command?("background")
        let root = try #require(editor.panel.contentView)
        let panel = try #require(controls(BackgroundPanel.self, in: root).first)
        let buttons = controls(ActionButton.self, in: panel)
        for (prefix, count) in [("Gradient ", 20), ("Background color #", 16)] {
            let matches = buttons.filter { $0.toolTip?.hasPrefix(prefix) == true }
            #expect(matches.count == count)
            var choices = Set<[[CGFloat]]>()
            for button in matches {
                #expect(button.sendAction(button.action, to: button.target))
                let background = try #require(canvas.drawing.background)
                try background.validate()
                choices.insert(background.colors)
            }
            #expect(choices.count == count)
        }
        let sliders = controls(NSSlider.self, in: panel)
        #expect(sliders.count == 4)
        for slider in sliders {
            slider.doubleValue = 10
            #expect(slider.sendAction(slider.action, to: slider.target))
        }
        let ratio = try #require(controls(NSPopUpButton.self, in: panel).first)
        ratio.selectItem(withTitle: "1:1")
        #expect(ratio.sendAction(ratio.action, to: ratio.target))
        let bottom = try #require(buttons.first { $0.toolTip == "Bottom right" })
        bottom.performClick(nil)
        let bg = try #require(canvas.drawing.background)
        #expect(bg.alignment == 8 && bg.padding == 10 && bg.inset == 10 && bg.shadow == 10 && bg.radius == 10)
        #expect(canvas.drawing.bounds == CGRect(x: -20, y: -80, width: 200, height: 200))
        let blurred = try #require(buttons.first { $0.title == "Blurred" })
        blurred.performClick(nil)
        #expect(canvas.drawing.background?.fill == .blurred)
        #expect(try canvas.drawing.render(source).width == 200)
        var wallpaper = canvas.drawing
        wallpaper.background?.wallpaper = try EmbeddedImage(source)
        wallpaper.background?.fill = .wallpaper
        canvas.commit(wallpaper)
        let (image, restored) = try Project.load(Project.save(source, canvas.drawing))
        #expect(restored == wallpaper)
        #expect(try rgba(restored.render(image), x: 1, y: 2) == [255, 0, 0, 255])
        let clear = try #require(buttons.first { $0.title == "Transparent" })
        clear.performClick(nil)
        #expect(canvas.drawing.background?.wallpaper == nil)
        #expect(try rgba(canvas.drawing.render(source), x: 1, y: 2)[3] == 0)
        let none = try #require(buttons.first { $0.toolTip == "Remove background" })
        none.performClick(nil)
        #expect(canvas.drawing == Drawing(image: source))
        canvas.undoEdit()
        #expect(canvas.drawing.background?.fill == .clear)
    }

    @Test @MainActor func editorWorkflowInlineEditing() throws {
        _ = NSApplication.shared
        let editor = Editor(image: try fixture())
        editor.panel.alphaValue = 0
        editor.panel.orderFront(nil)
        defer { editor.panel.orderOut(nil) }
        editor.panel.layoutIfNeeded()
        let canvas = editor.canvas
        canvas.tool = .text
        try editor.pointer(.leftMouseDown, 18, 18)
        try editor.pointer(.leftMouseUp, 18, 18)
        let first = try #require(editor.panel.firstResponder as? NSTextView)
        first.string = "First"
        #expect(canvas.textView(first, doCommandBy: #selector(NSResponder.insertNewline(_:))))
        canvas.tool = .move
        for cancel in [true, false] {
            try editor.pointer(.leftMouseDown, 24, 24, clicks: 2)
            try editor.pointer(.leftMouseUp, 24, 24, clicks: 2)
            let input = try #require(editor.panel.firstResponder as? NSTextView)
            #expect(input.string == "First")
            input.string = "Revised"
            let selector = cancel ? #selector(NSResponder.cancelOperation(_:)) : #selector(NSResponder.insertNewline(_:))
            #expect(canvas.textView(input, doCommandBy: selector))
            #expect(canvas.drawing.marks.map(\.text) == [cancel ? "First" : "Revised"])
        }
        canvas.undoEdit()
        #expect(canvas.drawing.marks.first?.text == "First")
        canvas.redoEdit()
        #expect(canvas.drawing.marks.first?.text == "Revised")
    }

    @Test @MainActor func editorWorkflowDrawingTools() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let editor = Editor(image: image)
        let canvas = editor.canvas
        editor.panel.alphaValue = 0
        editor.panel.orderFront(nil)
        defer { editor.panel.orderOut(nil) }
        editor.panel.layoutIfNeeded()
        let root = try #require(editor.panel.contentView)
        let strip = try #require(controls(ToolStrip.self, in: root).first)
        let buttons = controls(EditorButton.self, in: strip)
        let initial = try Raster.encode(canvas.drawing.render(image))
        for tool in Tool.allCases where ![.move, .crop, .image].contains(tool) {
            let button = try #require(buttons.first { $0.glyph == tool.group })
            #expect(button.sendAction(button.action, to: button.target))
            #expect(canvas.tool == tool.group)
            #expect(button.state == .on)
            if tool.group != tool { canvas.chooseVariant(tool) }
            if tool == .pixelate { canvas.applyStyle(weight: 26) }
            try editor.pointer(.leftMouseDown, 22, 22)
            if tool != .step && tool != .text {
                try editor.pointer(.leftMouseDragged, 50, 57)
                try editor.pointer(.leftMouseUp, 126, 80)
            } else {
                try editor.pointer(.leftMouseUp, 22, 22)
            }
            if tool == .text {
                let input = try #require(editor.panel.firstResponder as? NSTextView)
                input.string = "QA\n42"
                #expect(canvas.textView(input, doCommandBy: #selector(NSResponder.insertNewline(_:))))
            }
            let drawing = canvas.drawing
            #expect(drawing.marks.count == 1 && drawing.marks.first?.tool == tool)
            let pixels = try Raster.encode(drawing.render(image))
            #expect(pixels != initial, "\(tool) should change the image")
            let (base, reopened) = try Project.load(Project.save(image, drawing))
            #expect(reopened == drawing)
            #expect(try Raster.encode(reopened.render(base)) == pixels, "\(tool) changed on reopen")
            canvas.undoEdit()
            #expect(canvas.drawing.marks.isEmpty && !canvas.dirty)
            canvas.redoEdit()
            #expect(canvas.drawing == drawing)
            canvas.undoEdit()
        }
    }

    @Test @MainActor func editorWorkflowHandlesAndLayers() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let editor = Editor(image: image)
        let canvas = editor.canvas
        editor.panel.alphaValue = 0
        editor.panel.orderFront(nil)
        defer { editor.panel.orderOut(nil) }
        editor.panel.layoutIfNeeded()
        canvas.applyStyle(options: MarkStyle(arrow: .curved))
        try editor.pointer(.leftMouseDown, 20, 60)
        try editor.pointer(.leftMouseUp, 120, 60)
        canvas.tool = .move
        try editor.pointer(.leftMouseDown, 70, 40)
        try editor.pointer(.leftMouseUp, 70, 40)
        #expect(canvas.selectedMark?.tool == .arrow)
        try editor.pointer(.leftMouseDown, 70, 40)
        try editor.pointer(.leftMouseUp, 74, 16)
        #expect(canvas.selectedMark?.bend == CGPoint(x: 74, y: 16))
        canvas.undoEdit()
        #expect(canvas.drawing.marks.first?.bend == CGPoint(x: 70, y: 40))
        canvas.tool = .filled
        for color in [NSColor.green, .white] {
            canvas.applyStyle(color: color)
            try editor.pointer(.leftMouseDown, 24, 18)
            try editor.pointer(.leftMouseUp, 110, 72, flags: .shift)
            #expect(canvas.drawing.marks.last?.box.size == CGSize(width: 54, height: 54))
        }
        canvas.tool = .move
        try editor.pointer(.leftMouseDown, 35, 30)
        try editor.pointer(.leftMouseUp, 35, 30)
        canvas.editSelected("Back")
        #expect(try rgba(canvas.drawing.render(image), x: 35, y: 30) == [0, 255, 0, 255])
        canvas.editSelected("Front")
        #expect(try rgba(canvas.drawing.render(image), x: 35, y: 30) == [255, 255, 255, 255])
        try editor.pointer(.leftMouseDown, 78, 72)
        try editor.pointer(.leftMouseUp, 105, 83)
        #expect(canvas.selectedMark?.box == CGRect(x: 24, y: 18, width: 81, height: 65))
    }

    @Test @MainActor func editorWorkflowDragAndFileFormats() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let editor = Editor(image: image)
        let canvas = editor.canvas
        var state = canvas.drawing
        state.background = Backdrop(fill: .clear, padding: 20, radius: 0, shadow: 0)
        state.output = state.bounds.size
        state.marks = [Mark(tool: .cover, points: [.zero, CGPoint(x: 70, y: 60)], color: [1, 1, 1], width: 1)]
        canvas.commit(state)
        let root = try #require(editor.panel.contentView)
        let grip = try #require(controls(ExportGrip.self, in: root).first)
        let flat = try #require(try grip.render?())
        let promise = FlattenedImagePromise.make(flat)
        let data = try #require(promise.pasteboardPropertyList(forType: .png) as? Data)
        let png = try #require(NSBitmapImageRep(data: data)?.cgImage)
        #expect(png.width == 200 && png.height == 140)
        #expect(try rgba(png, x: 5, y: 5)[3] == 0)
        #expect(try rgba(png, x: 42, y: 40) == [0, 0, 0, 255])
        for dark in [false, true] {
            let jpeg = try Raster.encode(flat, jpegQuality: 0.92, dark: dark)
            let decoded = try #require(NSBitmapImageRep(data: jpeg)?.cgImage)
            #expect(decoded.width == png.width && decoded.height == png.height)
            let corner = try rgba(decoded, x: 4, y: 4)
            #expect(corner[3] == 255 && (dark ? corner[0] < 8 : corner[0] > 247))
            #expect(try rgba(decoded, x: 42, y: 40).prefix(3).allSatisfy { $0 < 8 })
        }
        #expect(canvas.drawing == state && canvas.canUndo)
    }
}
