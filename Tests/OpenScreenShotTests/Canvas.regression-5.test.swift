// Regression: ISSUE-005 — Continue step numbering after deleting, undoing and reopening labels
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorCounterContinuity() throws {
        _ = NSApplication.shared
        let image = try fixture()
        func place(_ editor: Editor, at x: CGFloat) throws {
            editor.canvas.tool = .step
            try editor.pointer(.leftMouseDown, x, 50)
            try editor.pointer(.leftMouseUp, x, 50)
        }
        let editor = Editor(image: image)
        editor.panel.alphaValue = 0
        editor.panel.orderFront(nil)
        defer { editor.panel.orderOut(nil) }
        let canvas = editor.canvas
        for x in [CGFloat(25), 80, 135] { try place(editor, at: x) }
        canvas.tool = .move
        try editor.pointer(.leftMouseDown, 80, 50)
        try editor.pointer(.leftMouseUp, 80, 50)
        canvas.editSelected("Delete")
        #expect(canvas.drawing.marks.map(\.text) == ["1", "3"])
        try place(editor, at: 80)
        #expect(canvas.drawing.marks.map(\.text) == ["1", "3", "4"])
        canvas.setCounter(7)
        try place(editor, at: 80)
        canvas.undoEdit()
        try place(editor, at: 80)
        #expect(canvas.drawing.marks.last?.text == "7")
        canvas.undoEdit()
        canvas.redoEdit()
        try place(editor, at: 80)
        #expect(canvas.drawing.marks.last?.text == "8")
        canvas.alphabetic = true
        canvas.setCounter(26)
        try place(editor, at: 25)
        #expect(canvas.drawing.marks.last?.text == "Z")

        let (source, state) = try Project.load(Project.save(image, canvas.drawing))
        let reopened = Editor(image: source, state: state)
        reopened.panel.alphaValue = 0
        reopened.panel.orderFront(nil)
        defer { reopened.panel.orderOut(nil) }
        try place(reopened, at: 135)
        #expect(reopened.canvas.drawing.marks.last?.text == "AA")
    }
}
