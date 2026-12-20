// Regression: ISSUE-003 — Unsaved edits still require confirmation after undo history is truncated
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorUndoLimitKeepsUnsavedChanges() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let canvas = Canvas(source: image, drawing: Drawing(image: image))
        let initial = canvas.drawing
        try canvas.resize(to: CGSize(width: 80, height: 50))
        canvas.undoEdit()
        #expect(canvas.drawing == initial && !canvas.dirty)
        for width in 200...300 {
            try canvas.resize(to: CGSize(width: width, height: 100))
        }
        for _ in 0..<100 { canvas.undoEdit() }
        #expect(!canvas.canUndo && canvas.canRedo)
        #expect(canvas.drawing.output.width == 200)
        #expect(canvas.dirty)
        canvas.redoEdit()
        canvas.undoEdit()
        #expect(canvas.dirty)
    }
}
