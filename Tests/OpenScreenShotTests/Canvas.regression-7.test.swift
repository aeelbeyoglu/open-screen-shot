// Regression: ISSUE-007 — Pan large images with Space and guard the viewport while drawing
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorPanAndInkLock() async throws {
        _ = NSApplication.shared
        let editor = Editor(image: try fixture())
        let host = editor.panel
        let canvas = editor.canvas
        host.alphaValue = 0
        host.setContentSize(CGSize(width: 805, height: 410))
        host.orderFront(nil)
        defer { host.orderOut(nil) }
        host.layoutIfNeeded()
        canvas.zoomCommand?(.factor(6))
        canvas.scroll(CGPoint(x: 70, y: 100))
        let before = editor.scroll.contentView.bounds.origin
        func space(_ kind: NSEvent.EventType) throws {
            let event = try #require(NSEvent.keyEvent(
                with: kind, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: host.windowNumber,
                context: nil, characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: 49))
            if kind == .keyDown { canvas.keyDown(with: event) } else { canvas.keyUp(with: event) }
        }
        canvas.tool = .pen
        try space(.keyDown)
        try editor.pointer(.leftMouseDown, 80, 40)
        try editor.pointer(.leftMouseDragged, 85, 45)
        try editor.pointer(.leftMouseUp, 80, 40)
        try space(.keyUp)
        let after = editor.scroll.contentView.bounds.origin
        #expect(after == CGPoint(x: before.x - 30, y: before.y - 30))
        #expect(!canvas.dirty && canvas.drawing.marks.isEmpty)
        let root = try #require(host.contentView)
        let lock = try #require(controls(EditorButton.self, in: root).first { $0.toolTip == "Unlock canvas" })
        let wheel = try #require(CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
                                        wheelCount: 1, wheel1: -16, wheel2: 0, wheel3: 0))
        let event = try #require(NSEvent(cgEvent: wheel))
        #expect(event.scrollingDeltaY != 0)
        editor.scroll.scrollWheel(with: event)
        // Allow the same smooth-scrolling interval for both halves of the test.
        try await Task.sleep(for: .milliseconds(200))
        #expect(editor.scroll.contentView.bounds.origin == after)
        #expect(lock.sendAction(lock.action, to: lock.target))
        #expect(lock.toolTip == "Lock canvas")
        canvas.tool = .marker
        #expect(!lock.isHidden && lock.toolTip == "Lock canvas")
        editor.scroll.scrollWheel(with: event)
        try await Task.sleep(for: .milliseconds(200))
        #expect(editor.scroll.contentView.bounds.origin != after)
        try editor.pointer(.leftMouseDown, 80, 42)
        try editor.pointer(.leftMouseUp, 91, 45)
        #expect(canvas.drawing.marks.map(\.tool) == [.marker])
        canvas.tool = .arrow
        #expect(lock.isHidden)
    }
}
