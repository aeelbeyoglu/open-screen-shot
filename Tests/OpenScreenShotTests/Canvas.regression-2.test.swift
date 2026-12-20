// Regression: ISSUE-002 — Keep the locked aspect ratio when a crop exceeds the source
// Found by /qa on 2026-12-20
// Report: .gstack/qa-reports/run-20261220T173721Z/qa-report-editor-2026-12-20.md
import AppKit
import Testing
@testable import OpenScreenShot

extension OpenScreenShotTests {
    @Test @MainActor func editorLockedCropBounds() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let canvas = Canvas(source: image, drawing: Drawing(image: image))
        canvas.tool = .crop
        let bar = CropBar()
        bar.bind(canvas, resize: {})
        canvas.changed = { bar.refresh() }
        let width = try #require(bar.subviews.compactMap { $0 as? NSTextField }
            .first { $0.accessibilityLabel() == "Crop width" })
        let swap = try #require(bar.subviews.compactMap { $0 as? EditorButton }
            .first { $0.toolTip == "Swap width and height" })
        canvas.setCropRatio(1)
        width.integerValue = 150
        #expect(width.sendAction(width.action, to: width.target))
        #expect(canvas.cropRect == CGRect(x: 30, y: 0, width: 100, height: 100))
        canvas.setCropRatio(16 / 9)
        swap.performClick(nil)
        #expect(canvas.cropRect.size == CGSize(width: 56, height: 100))
        #expect(canvas.drawing.crop.contains(canvas.cropRect))
        canvas.endCrop(apply: true)
        let output = try canvas.drawing.render(image)
        #expect(output.width == 56 && output.height == 100)
        canvas.undoEdit()
        canvas.tool = .crop
        canvas.setCropSize(CGSize(width: 240, height: 45))
        #expect(canvas.cropRect.size == CGSize(width: 160, height: 45))
    }
}
