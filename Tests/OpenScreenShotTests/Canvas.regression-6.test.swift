// Regression: ISSUE-006 — Spotlight must dim imported pixels and update existing regions when strength changes
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorLayeredSpotlight() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let editor = Editor(image: image)
        editor.panel.alphaValue = 0
        editor.panel.orderFront(nil)
        defer { editor.panel.orderOut(nil) }
        let canvas = editor.canvas
        try canvas.insert(image)
        let layer = try #require(canvas.selectedMark?.box)
        #expect(layer.contains(CGPoint(x: 40, y: 30)))
        canvas.tool = .spotlight
        try editor.pointer(.leftMouseDown, 60, 20)
        try editor.pointer(.leftMouseUp, 95, 45)
        let first = try canvas.drawing.render(image)
        let outside = try rgba(first, x: 40, y: 30)
        #expect(outside[0] < 200)
        #expect(try rgba(first, x: 70, y: 30) == [255, 0, 0, 255])
        editor.intensity.doubleValue = 15
        #expect(editor.intensity.sendAction(editor.intensity.action, to: editor.intensity.target))
        let light = try canvas.drawing.render(image)
        let edge = try rgba(light, x: 5, y: 30)
        #expect(edge[0] > 200 && edge[0] < 240)
        #expect(try rgba(light, x: 40, y: 30) == edge)
        canvas.undoEdit()
        #expect(editor.intensity.integerValue == 40)
        #expect(try rgba(canvas.drawing.render(image), x: 40, y: 30) == outside)
        canvas.redoEdit()
        #expect(editor.intensity.integerValue == 15)
        try editor.pointer(.leftMouseDown, 85, 20)
        try editor.pointer(.leftMouseUp, 115, 45)
        let (_, saved) = try Project.load(Project.save(image, canvas.drawing))
        let result = try saved.render(image)
        #expect(try rgba(result, x: 40, y: 30) == edge)
        #expect(try rgba(result, x: 90, y: 30) == [255, 0, 0, 255])
    }
}
