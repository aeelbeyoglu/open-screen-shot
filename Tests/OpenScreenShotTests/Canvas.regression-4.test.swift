// Regression: ISSUE-004 — Background styling and rotation must respect the output frame
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorBackgroundOutputSize() throws {
        _ = NSApplication.shared
        let image = try fixture()
        var state = Drawing(image: image)
        state.background = Backdrop(ratio: 16 / 9)
        state.output = state.bounds.size
        let editor = Editor(image: image, state: state)
        let canvas = editor.canvas
        let custom = CGSize(width: 320, height: 180)
        try canvas.resize(to: custom)
        canvas.command?("background")
        let content = try #require(editor.panel.contentView)
        let gradient = try #require(controls(ActionButton.self, in: content).first { $0.toolTip == "Gradient 2" })
        gradient.performClick(nil)
        #expect(canvas.drawing.background?.colors != state.background?.colors)
        let painted = try canvas.drawing.render(image)
        #expect(painted.width == 320 && painted.height == 180)
        canvas.undoEdit()
        canvas.undoEdit()
        #expect(canvas.drawing == state)

        canvas.tool = .crop
        canvas.reorient(flip: false)
        #expect(canvas.pendingOutput == canvas.drawing.bounds.size)
        canvas.endCrop(apply: true)
        let rotated = try canvas.drawing.render(image)
        #expect(rotated.width > rotated.height)
        canvas.undoEdit()

        canvas.tool = .crop
        try canvas.resize(to: custom)
        canvas.reorient(flip: false)
        #expect(canvas.pendingOutput == custom)
        canvas.endCrop(apply: true)
        let (source, loaded) = try Project.load(Project.save(image, canvas.drawing))
        let exported = try loaded.render(source)
        #expect(exported.width == 320 && exported.height == 180)
    }
}
