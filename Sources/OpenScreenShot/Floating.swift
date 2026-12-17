import AppKit

enum ItemAction {
    case edit, save, copy, pin, text, remove, dismiss
}

typealias HandleItem = (Capture, ItemAction) -> Void

final class PinPanel: NSPanel {
    var locked: Bool = false {
        didSet { ignoresMouseEvents = locked; title = locked ? "Locked · Unlock from menu bar" : "Pinned" }
    }
    override var canBecomeKey: Bool { !locked }

    override func keyDown(with event: NSEvent) {
        let d: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
        var p = frame.origin
        switch event.keyCode {
        case 53: performClose(nil); return
        case 123: p.x -= d
        case 124: p.x += d
        case 125: p.y -= d
        case 126: p.y += d
        default: super.keyDown(with: event); return
        }
        setFrameOrigin(p)
    }
}

@MainActor final class Pin: NSObject, NSWindowDelegate {
    let panel: PinPanel
    let item: Capture
    private let preview = NSImageView()
    var onClose: (() -> Void)?

    init(_ item: Capture, image: CGImage, handle: @escaping HandleItem) {
        self.item = item
        let scale = min(450 / CGFloat(image.width), 420 / CGFloat(image.height), 1)
        panel = PinPanel(contentRect: .init(x: 0, y: 0, width: max(290, CGFloat(image.width) * scale),
                                           height: max(156, CGFloat(image.height) * scale + 40)),
                         styleMask: [.titled, .closable, .resizable, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.minSize = NSSize(width: 284, height: 112)
        panel.title = "Pinned"
        preview.image = image.displayImage
        preview.imageScaling = .scaleProportionallyUpOrDown
        let alpha = NSSlider(value: 1, minValue: 0.2, maxValue: 1, target: self, action: #selector(fade(_:)))
        alpha.setAccessibilityLabel("Opacity")
        let bar = row([
            ActionButton("", "lock", hint: "Click through • Unlock from menu bar") { [weak self] in self?.panel.locked = true },
            ActionButton("", "doc.on.doc", hint: "Copy") { handle(item, .copy) },
            ActionButton("", "square.and.arrow.down", hint: "Save") { handle(item, .save) },
            alpha
        ])
        panelBody([preview, bar], in: panel.contentView!, margin: 7, gap: 5)
        panel.center()
        keepVisible()
        panel.orderFrontRegardless()
    }
    @objc func fade(_ slider: NSSlider) { panel.alphaValue = slider.doubleValue }
    func keepVisible() {
        guard !NSScreen.screens.contains(where: { $0.visibleFrame.intersection(panel.frame).width > 80 && $0.visibleFrame.intersection(panel.frame).height > 60 }) else { return }
        if let screen = NSScreen.main {
            panel.setFrameOrigin(.init(x: screen.visibleFrame.midX - panel.frame.width/2, y: screen.visibleFrame.midY - panel.frame.height/2))
        }
    }
    func windowWillClose(_ notification: Notification) { onClose?() }
}
