// Regression: ISSUE-008 — Preview and cancel background changes as part of a crop
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorCropBackgroundTransaction() throws {
        _ = NSApplication.shared
        let source = try fixture()
        let editor = Editor(image: source)
        let canvas = editor.canvas
        let content = try #require(editor.panel.contentView)
        let original = canvas.drawing
        canvas.tool = .crop
        let key = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: editor.panel.windowNumber,
            context: nil, characters: "b", charactersIgnoringModifiers: "b", isARepeat: false, keyCode: 11))
        canvas.keyDown(with: key)
        #expect(!controls(BackgroundPanel.self, in: content).isEmpty)
        let toggle = try #require(controls(EditorButton.self, in: content).first { $0.toolTip == "Crop background (B)" })
        func preview() throws {
            let panel = try #require(controls(BackgroundPanel.self, in: content).first)
            let choice = try #require(controls(ActionButton.self, in: panel).first { $0.toolTip == "Gradient 3" })
            #expect(choice.sendAction(choice.action, to: choice.target))
            canvas.setCropRatio(1)
            #expect(canvas.pendingOutput == CGSize(width: 228, height: 228))
            #expect(canvas.drawing.background?.fill == .gradient)
            #expect(!canvas.canUndo)
        }
        try preview()
        canvas.endCrop(apply: false)
        #expect(canvas.drawing == original && !canvas.dirty)
        #expect(controls(BackgroundPanel.self, in: content).isEmpty)
        canvas.tool = .crop
        #expect(toggle.sendAction(toggle.action, to: toggle.target))
        try preview()
        canvas.endCrop(apply: true)
        let flat = try canvas.drawing.render(source)
        #expect(flat.width == 228 && flat.height == 228)
        canvas.undoEdit()
        #expect(canvas.drawing == original && !canvas.canUndo)
        canvas.redoEdit()
        #expect(canvas.drawing.background != nil && canvas.drawing.crop.width == 100)
    }
}
