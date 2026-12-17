import AppKit
import CoreImage

private final class PreviewButton: NSButton {
    private let perform: () -> Void
    private let symbol: String?

    init(_ name: String, symbol: String? = nil, frame: CGRect, perform: @escaping () -> Void) {
        self.perform = perform
        self.symbol = symbol
        super.init(frame: frame)
        isBordered = false
        title = name
        setAccessibilityLabel(name)
        toolTip = name
        appearance = NSAppearance(named: .aqua)
        target = self
        action = #selector(clicked)
        if let symbol {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: name)?
                .withSymbolConfiguration(.init(pointSize: symbol == "xmark" ? 8 : 10, weight: .bold))
        }
    }

    required init?(coder: NSCoder) { fatalError() }
    @objc private func clicked() { perform() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.height / 2
        NSColor.white.withAlphaComponent(isHighlighted ? 1 : 0.7).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius).fill()
        if let image, symbol != nil {
            NSGraphicsContext.saveGraphicsState()
            let transform = NSAffineTransform()
            transform.translateX(by: bounds.midX, yBy: bounds.midY)
            if symbol == "pin.fill" { transform.rotate(byDegrees: 45) }
            transform.concat()
            image.draw(in: NSRect(x: -image.size.width / 2, y: -image.size.height / 2,
                                  width: image.size.width, height: image.size.height))
            NSGraphicsContext.restoreGraphicsState()
        } else {
            let text = title as NSString
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12, weight: .medium),
                .foregroundColor: NSColor(white: 0.13, alpha: 1)
            ]
            let size = text.size(withAttributes: attributes)
            text.draw(at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2), withAttributes: attributes)
        }
    }
}

private final class PreviewTint: NSView {
    private static let renderer = CIContext(options: [.cacheIntermediates: false])
    private var blurred: CGImage?

    // Blur just the thumbnail. A window backdrop filter also blurs the desktop and can
    // leave a stale effect behind when the overlay moves or the pointer exits.
    func prepare(_ image: NSImage?) {
        guard blurred == nil, let cg = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        let size = CGSize(width: bounds.width * 2, height: bounds.height * 2)
        let scale = max(size.width / CGFloat(cg.width), size.height / CGFloat(cg.height))
        let scaled = CIImage(cgImage: cg).transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let crop = CGRect(x: floor(scaled.extent.midX - size.width / 2),
                          y: floor(scaled.extent.midY - size.height / 2), width: size.width, height: size.height)
        let blur = scaled.clampedToExtent().applyingGaussianBlur(sigma: 16)
        blurred = Self.renderer.createCGImage(blur, from: crop)
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        if let blurred { NSGraphicsContext.current?.cgContext.draw(blurred, in: bounds) }
        NSColor.black.withAlphaComponent(0.43).setFill()
        bounds.fill(using: .sourceOver)
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private final class PreviewSurface: NSView {
    let image = DragImage()
    let badge = label("", size: 11, weight: .medium, color: .white)
    private var controls: [PreviewButton] = []
    private let shade = PreviewTint()
    override var isFlipped: Bool { true }

    init(item: Capture, size: CGSize, handle: @escaping HandleItem) {
        super.init(frame: CGRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.cornerRadius = 18
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        layer?.borderColor = NSColor.black.withAlphaComponent(0.16).cgColor
        layer?.borderWidth = 1
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        image.image = item.thumbnail() ?? icon("film", "Video", 60)
        image.item = item
        image.setAccessibilityLabel(item.title)
        image.onClick = { handle(item, .edit) }
        image.imageScaling = .scaleAxesIndependently
        image.frame = bounds
        if let original = image.image?.size, original.width > 0, original.height > 0 {
            let scale = max(size.width / original.width, size.height / original.height)
            let w = original.width * scale, h = original.height * scale
            image.frame = CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
        }
        addSubview(image)
        shade.frame = bounds
        shade.isHidden = true
        addSubview(shade)

        func add(_ name: String, _ action: ItemAction, _ symbol: String?, _ frame: CGRect) {
            let button = PreviewButton(name, symbol: symbol, frame: frame) { handle(item, action) }
            button.isHidden = true
            addSubview(button)
            controls.append(button)
        }
        add("Dismiss", .dismiss, "xmark", CGRect(x: 6, y: 6, width: 22, height: 22))
        if item.movie {
            add("Review", .edit, nil, CGRect(x: 72, y: 43, width: 66, height: 27))
        } else {
            add("Pin to Screen", .pin, "pin.fill", CGRect(x: 182, y: 6, width: 22, height: 22))
            add("Annotate", .edit, "pencil", CGRect(x: 6, y: 122, width: 22, height: 22))
            add("Recognize Text", .text, "text.viewfinder", CGRect(x: 182, y: 122, width: 22, height: 22))
            add("Copy", .copy, nil, CGRect(x: 79, y: 43, width: 52, height: 27))
        }
        add("Save", .save, nil, CGRect(x: 80, y: 80, width: 50, height: 27))
        if !item.movie { controls.last?.toolTip = "Save · Hold Option to choose a location" }
        badge.alignment = .center
        badge.drawsBackground = true
        badge.backgroundColor = .black.withAlphaComponent(0.68)
        badge.wantsLayer = true
        badge.layer?.cornerRadius = 7
        badge.layer?.masksToBounds = true
        badge.isHidden = true
        addSubview(badge)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    required init?(coder: NSCoder) { fatalError() }

    func showActions(_ visible: Bool) {
        if visible { shade.prepare(image.image) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        shade.isHidden = !visible
        controls.forEach { $0.isHidden = !visible }
        CATransaction.commit()
    }
    override func mouseEntered(with event: NSEvent) { showActions(true) }
    override func mouseExited(with event: NSEvent) { showActions(false) }
}

@MainActor final class PreviewCard {
    static let size = CGSize(width: 210, height: 150)
    let item: Capture
    let panel: NSPanel
    let displayID: CGDirectDisplayID?
    private let surface: PreviewSurface

    init(_ item: Capture, screen: NSScreen?, handle: @escaping HandleItem) {
        self.item = item
        displayID = screen?.displayID
        panel = NSPanel(contentRect: CGRect(origin: .zero, size: Self.size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        surface = PreviewSurface(item: item, size: Self.size, handle: handle)
        panel.contentView = surface
        installShadow()
        surface.image.onDrop = { keep in
            if !keep && !item.isPrivate { handle(item, .dismiss) }
        }
        showOverflow(0)
    }

    // Keep the shadow outside the panel's hit region so the desktop around the card stays usable.
    private func installShadow() {
        let frame = panel.frame.insetBy(dx: -65, dy: -80)
        let shadow = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        shadow.ignoresMouseEvents = true
        shadow.hidesOnDeactivate = false
        shadow.isOpaque = false
        shadow.backgroundColor = .clear
        shadow.hasShadow = false
        shadow.collectionBehavior = panel.collectionBehavior
        shadow.contentView?.wantsLayer = true
        let layer = shadow.contentView?.layer
        let rect = CGRect(origin: CGPoint(x: 65, y: 80), size: Self.size)
        layer?.shadowPath = CGPath(roundedRect: rect, cornerWidth: 18, cornerHeight: 18, transform: nil)
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOffset = CGSize(width: 0, height: -16)
        layer?.shadowOpacity = 0.58
        layer?.shadowRadius = 23
        panel.addChildWindow(shadow, ordered: .below)
    }

    func showOverflow(_ count: Int) {
        let label = surface.badge
        let parts = [item.isPrivate ? "Private" : nil, count > 0 ? "\(count) more in History" : nil].compactMap { $0 }
        label.isHidden = parts.isEmpty
        label.stringValue = parts.joined(separator: " · ")
        let width = min(150, label.intrinsicContentSize.width + 12)
        label.frame = CGRect(x: (Self.size.width - width) / 2, y: 8, width: width, height: 17)
    }

    func show(at point: CGPoint) {
        if panel.isVisible && panel.frame.origin == point { return }
        let animate = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !panel.isVisible {
            panel.setFrameOrigin(animate ? CGPoint(x: point.x - Self.size.width - 40, y: point.y) : point)
            panel.orderFrontRegardless()
        }
        if animate {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(CGRect(origin: point, size: Self.size), display: true)
            }
        } else { panel.setFrameOrigin(point) }
    }

    func close() { panel.orderOut(nil) }
}
