import AppKit

final class CropBar: NSView {
    override var isFlipped: Bool { true }
    private weak var canvas: Canvas?
    private let ratio = EditorButton("Freeform", hint: "Crop aspect ratio")
    private let width = NSTextField()
    private let height = NSTextField()
    private let swap = EditorButton("", "arrow.left.arrow.right", hint: "Swap width and height")
    private let background = EditorButton("", "photo", hint: "Crop background (B)")
    private let rotate = EditorButton("", "rotate.left.fill", hint: "Rotate left")
    private let flip = EditorButton(
        "", "arrow.left.and.right.righttriangle.left.righttriangle.right.fill", hint: "Flip horizontally")
    private let output = EditorButton("", hint: "Resize image…")
    private let caption = label("Image size", size: 12, color: .secondaryLabelColor)
    private let cancel = EditorButton("Cancel", hint: "Cancel crop (Esc)")
    private let apply = EditorButton("Crop", hint: "Apply crop (Return)")

    func bind(_ canvas: Canvas, resize: @escaping () -> Void) {
        self.canvas = canvas
        for view in [ratio, width, height, swap, background, rotate, flip, caption, output, cancel, apply] as [NSView] {
            addSubview(view)
        }
        for field in [width, height] {
            field.alignment = .center
            field.target = self
            field.action = #selector(change(_:))
            field.cell?.sendsActionOnEndEditing = true
            field.setAccessibilityLabel(field === width ? "Crop width" : "Crop height")
        }
        ratio.dropdown = true
        ratio.invoke = { [weak self] in self?.presets() }
        background.invoke = { [weak canvas] in canvas?.command?("background") }
        swap.invoke = { [weak canvas] in
            guard let canvas else { return }
            if canvas.cropRatio > 0 { canvas.cropRatio = 1 / canvas.cropRatio }
            canvas.setCropSize(CGSize(width: canvas.cropRect.height, height: canvas.cropRect.width))
        }
        rotate.invoke = { [weak canvas] in canvas?.reorient(flip: false) }
        flip.invoke = { [weak canvas] in canvas?.reorient(flip: true) }
        if flip.image == nil { flip.image = icon("arrow.left.and.right", "Flip horizontally") }
        output.dropdown = true
        output.invoke = resize
        cancel.invoke = { [weak canvas] in canvas?.endCrop(apply: false) }
        apply.invoke = { [weak canvas] in canvas?.endCrop(apply: true) }
        apply.face = .primary
    }

    private static let presets: [(String, CGFloat)] = [
        ("Freeform", 0), ("Square", 1), ("4:3", 4 / 3), ("3:2", 3 / 2),
        ("16:9", 16 / 9), ("9:16", 9 / 16), ("2:3", 2 / 3), ("3:4", 3 / 4),
    ]
    private func presets() {
        let menu = NSMenu()
        for (name, value) in Self.presets {
            let item = MenuAction(name) { [weak self] in
                self?.canvas?.setCropRatio(value)
                self?.refresh()
            }
            item.state = canvas?.cropRatio == value ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: CGPoint(x: 0, y: 30), in: ratio)
        window?.makeFirstResponder(canvas)
    }
    @objc private func change(_ field: NSTextField) {
        guard let canvas, canvas.isCropping else { return }
        var w = CGFloat(width.integerValue), h = CGFloat(height.integerValue)
        if w < 1 || h < 1 {
            refresh()
            return
        }
        if canvas.cropRatio > 0 {
            if field === width { h = w / canvas.cropRatio } else { w = h * canvas.cropRatio }
        }
        canvas.setCropSize(CGSize(width: w, height: h))
        window?.makeFirstResponder(canvas)
    }

    func refresh() {
        guard let canvas else { return }
        let size = canvas.pendingOutput
        output.title = "\(Int(size.width)) × \(Int(size.height)) px"
        output.font = .systemFont(ofSize: 12, weight: .medium)
        ratio.title = Self.presets.first(where: { abs($0.1 - canvas.cropRatio) < 0.001 })?.0 ?? "Custom"
        width.integerValue = Int(canvas.cropRect.width)
        height.integerValue = Int(canvas.cropRect.height)
    }
    override func layout() {
        super.layout()
        let w = bounds.width
        ratio.frame = CGRect(x: 0, y: 13, width: 100, height: 26)
        width.frame = CGRect(x: 110, y: 14, width: 55, height: 24)
        swap.frame = CGRect(x: 169, y: 13, width: 30, height: 26)
        height.frame = CGRect(x: 203, y: 14, width: 55, height: 24)
        background.frame = CGRect(x: 269, y: 13, width: 36, height: 26)
        rotate.frame = CGRect(x: 316, y: 13, width: 36, height: 26)
        flip.frame = CGRect(x: 358, y: 13, width: 36, height: 26)
        caption.isHidden = w < 765
        caption.frame = CGRect(x: 416, y: 18, width: 70, height: 17)
        output.frame = CGRect(x: caption.isHidden ? 405 : 491, y: 13, width: 136, height: 26)
        cancel.frame = CGRect(x: w - 126, y: 13, width: 62, height: 26)
        apply.frame = CGRect(x: w - 54, y: 13, width: 54, height: 26)
    }
}
