// Regression: ISSUE-001 — Commit the pointer position at release, including the edge of an opaque cover
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension Editor {
    func pointer(
        _ kind: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat,
        flags: NSEvent.ModifierFlags = [], clicks: Int = 1
    ) throws {
        let bounds = canvas.drawing.bounds
        let pixel = CGPoint(x: (x - bounds.minX) * canvas.zoom, y: (y - bounds.minY) * canvas.zoom)
        let event = try #require(NSEvent.mouseEvent(
            with: kind, location: canvas.convert(pixel, to: nil), modifierFlags: flags, timestamp: 0,
            windowNumber: panel.windowNumber, context: nil, eventNumber: 1, clickCount: clicks, pressure: 1))
        panel.sendEvent(event)
    }
}

extension OpenScreenShotTests {
    @Test @MainActor func editorReleasePosition() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let editor = Editor(image: image)
        editor.panel.alphaValue = 0
        editor.panel.orderFront(nil)
        defer { editor.panel.orderOut(nil) }
        editor.panel.layoutIfNeeded()
        let canvas = editor.canvas
        canvas.tool = .cover
        try editor.pointer(.leftMouseDown, 20, 20)
        try editor.pointer(.leftMouseDragged, 63, 51)
        try editor.pointer(.leftMouseUp, 93, 75)
        let output = try canvas.drawing.render(image)
        #expect(try rgba(output, x: 90, y: 72) == [0, 0, 0, 255])
        #expect(try rgba(output, x: 96, y: 72) == [0, 0, 255, 255])
        canvas.undoEdit()
        #expect(canvas.drawing.marks.isEmpty)
        canvas.tool = .line
        try editor.pointer(.leftMouseDown, 20, 20)
        try editor.pointer(.leftMouseUp, 91, 30)
        #expect(canvas.drawing.marks.last?.points.last == CGPoint(x: 91, y: 30))
        canvas.tool = .crop
        try editor.pointer(.leftMouseDown, 20, 20)
        try editor.pointer(.leftMouseDragged, 60, 40)
        try editor.pointer(.leftMouseUp, 100, 80)
        #expect(canvas.cropRect == CGRect(x: 20, y: 20, width: 80, height: 60))
        canvas.endCrop(apply: false)
    }
}
