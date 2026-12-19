import AppKit
import UniformTypeIdentifiers

extension NSColor {
    // Resolve against the control's own material, including a dark floating HUD.
    static let captureAction = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .white : .black
    }
    static let captureAccentInk = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1, green: 160/255, blue: 208/255, alpha: 1)
            : NSColor(srgbRed: 174/255, green: 17/255, blue: 97/255, alpha: 1)
    }
}

extension NSView {
    @discardableResult func size(_ width: CGFloat? = nil, _ height: CGFloat? = nil) -> Self {
        translatesAutoresizingMaskIntoConstraints = false
        if let width { widthAnchor.constraint(equalToConstant: width).isActive = true }
        if let height { heightAnchor.constraint(equalToConstant: height).isActive = true }
        return self
    }

    func embed(_ child: NSView, _ inset: CGFloat = 0) {
        addSubview(child)
        pinEdges(of: child, inset: inset)
    }

    fileprivate func pinEdges(of child: NSView, inset: CGFloat = 0) {
        child.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            child.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
            child.topAnchor.constraint(equalTo: topAnchor, constant: inset),
            child.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset)
        ])
    }
}

/// Put related controls in a single material. The image and its overlays stay outside it.
@MainActor enum ControlSurface {
    static func group(_ content: NSView, radius: CGFloat = 20, floating: Bool = false) -> NSView {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = radius
            glass.contentView = content
            glass.pinEdges(of: content)
            return glass
        }
        #endif
        guard floating else { return content }
        let hud = NSVisualEffectView()
        hud.material = .hudWindow
        hud.state = .active
        hud.appearance = NSAppearance(named: .darkAqua)
        hud.wantsLayer = true
        hud.layer?.cornerRadius = radius
        hud.layer?.masksToBounds = true
        hud.layer?.borderWidth = 1
        hud.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        hud.embed(content)
        return hud
    }

    static func toolbar(_ content: NSView) -> NSView {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            let container = NSGlassEffectContainerView()
            container.spacing = 0
            container.contentView = content
            container.pinEdges(of: content)
            return container
        }
        #endif
        return content
    }
}

func icon(_ name: String, _ label: String, _ size: CGFloat = 15) -> NSImage? {
    NSImage(systemSymbolName: name, accessibilityDescription: label)?
        .withSymbolConfiguration(.init(pointSize: size, weight: .medium))
}

@MainActor func label(_ text: String, size: CGFloat = 13, weight: NSFont.Weight = .regular,
                      color: NSColor = .labelColor) -> NSTextField {
    let view = NSTextField(labelWithString: text)
    view.font = .systemFont(ofSize: size, weight: weight)
    view.textColor = color
    view.lineBreakMode = .byTruncatingTail
    return view
}

@MainActor func row(_ views: [NSView], gap: CGFloat = 8) -> NSStackView {
    let stack = NSStackView(views: views)
    stack.orientation = .horizontal
    stack.alignment = .centerY
    stack.spacing = gap
    stack.detachesHiddenViews = true
    return stack
}

@MainActor func column(_ views: [NSView], gap: CGFloat = 10) -> NSStackView {
    let stack = NSStackView(views: views)
    stack.orientation = .vertical
    stack.alignment = .leading
    stack.spacing = gap
    return stack
}

@MainActor func spacer() -> NSView {
    let v = NSView()
    v.setContentHuggingPriority(.init(1), for: .horizontal)
    v.setContentCompressionResistancePriority(.init(1), for: .horizontal)
    return v
}

@MainActor func line() -> NSBox {
    let v = NSBox()
    v.boxType = .separator
    return v
}

@MainActor func panelBody(_ views: [NSView], in parent: NSView, margin: CGFloat = 18, gap: CGFloat = 12) {
    let stack = column(views, gap: gap)
    parent.embed(stack, margin)
    for child in views { child.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true }
}

class ActionButton: NSButton {
    var invoke: () -> Void
    init(_ title: String, _ symbol: String? = nil, hint: String? = nil, action: @escaping () -> Void) {
        self.invoke = action
        super.init(frame: .zero)
        self.title = title
        let help = hint ?? title
        toolTip = help
        setAccessibilityLabel(help)
        bezelStyle = .rounded
        if let symbol {
            image = icon(symbol, help)
            imagePosition = title.isEmpty ? .imageOnly : .imageLeading
        }
        target = self
        self.action = #selector(run)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func run() { invoke() }
    @discardableResult func glass() -> Self {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) { bezelStyle = .glass }
        #endif
        return self
    }
    @discardableResult func primary() -> Self {
        glass()
        bezelColor = .captureAction
        keyEquivalent = "\r"
        return self
    }
}

final class MenuAction: NSMenuItem {
    private let invoke: () -> Void
    init(_ title: String, _ symbol: String? = nil, key: String = "", action: @escaping () -> Void) {
        self.invoke = action
        super.init(title: title, action: #selector(run), keyEquivalent: key)
        if key == "," { allowsAutomaticKeyEquivalentLocalization = false }
        target = self
        if let symbol { image = icon(symbol, title) }
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func run() { invoke() }
}

@MainActor func checkbox(_ title: String, _ enabled: Bool = false) -> NSButton {
    let box = NSButton(checkboxWithTitle: title, target: nil, action: nil)
    box.state = enabled ? .on : .off
    return box
}

@MainActor func popup(_ entries: [String], index: Int = 0) -> NSPopUpButton {
    let p = NSPopUpButton()
    p.addItems(withTitles: entries)
    p.selectItem(at: index)
    return p
}

@MainActor func alert(_ heading: String, _ message: String, _ actions: [String] = ["OK"],
                      style: NSAlert.Style = .informational, accessory: NSView? = nil) -> Int {
    NSApp.activate(ignoringOtherApps: true)
    let a = NSAlert()
    a.messageText = heading
    a.informativeText = message
    a.alertStyle = style
    a.accessoryView = accessory
    for title in actions { a.addButton(withTitle: title) }
    if let input = accessory as? NSTextField { a.window.initialFirstResponder = input }
    if let button = a.buttons.last, button.title == "Cancel" { button.keyEquivalent = "\u{1b}" }
    return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
}

@MainActor func report(_ error: Error) {
    _ = alert(OpenScreenShot.name, error.localizedDescription, style: .warning)
}

@MainActor func makeWindow(_ title: String, width: CGFloat, height: CGFloat, resizable: Bool = true) -> NSWindow {
    let mask: NSWindow.StyleMask = resizable ? [.titled, .closable, .resizable, .miniaturizable] : [.titled, .closable]
    let w = NSWindow(contentRect: .init(x: 0, y: 0, width: width, height: height),
                     styleMask: mask, backing: .buffered, defer: false)
    w.title = title
    w.isReleasedWhenClosed = false
    w.center()
    return w
}

extension NSWindow {
    func present() {
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
    }
}

@MainActor func savePanel(_ name: String, type: UTType, accessory: NSView? = nil) -> URL? {
    let p = NSSavePanel()
    p.nameFieldStringValue = name
    p.canCreateDirectories = true
    p.allowedContentTypes = [type]
    p.accessoryView = accessory
    NSApp.activate(ignoringOtherApps: true)
    return p.runModal() == .OK ? p.url : nil
}

final class DragImage: NSImageView, NSDraggingSource {
    var item: Capture?
    var onClick: (() -> Void)?
    var onDrop: ((_ keepPreview: Bool) -> Void)?
    private var origin = NSPoint.zero
    private var dragging = false
    override func mouseDown(with event: NSEvent) { origin = event.locationInWindow; dragging = false }
    override func mouseDragged(with event: NSEvent) {
        guard let item, let image, !dragging, hypot(event.locationInWindow.x - origin.x, event.locationInWindow.y - origin.y) > 4 else { return }
        dragging = true
        let promise = CapturePromise(item).provider()
        let drag = NSDraggingItem(pasteboardWriter: promise)
        let frame = visibleRect
        let scale = min(frame.width / image.size.width, frame.height / image.size.height)
        let width = image.size.width * scale, height = image.size.height * scale
        drag.setDraggingFrame(CGRect(x: frame.midX - width / 2, y: frame.midY - height / 2,
                                     width: width, height: height), contents: image)
        beginDraggingSession(with: [drag], event: event, source: self)
    }
    override func mouseUp(with event: NSEvent) { if !dragging { onClick?() } }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        if !operation.isEmpty { onDrop?(NSEvent.modifierFlags.contains(.option)) }
    }
}

final class CapturePromise: NSObject, NSFilePromiseProviderDelegate {
    private let item: Capture
    init(_ item: Capture) { self.item = item }

    func provider() -> NSFilePromiseProvider {
        let provider = NSFilePromiseProvider(fileType: (item.movie ? UTType.mpeg4Movie : .png).identifier, delegate: self)
        // The delegate is weak. Finder can request the file after the preview closes.
        provider.userInfo = self
        return provider
    }

    func filePromiseProvider(_ filePromiseProvider: NSFilePromiseProvider, fileNameForType fileType: String) -> String {
        item.name
    }
    func operationQueue(for filePromiseProvider: NSFilePromiseProvider) -> OperationQueue { .main }
    func filePromiseProvider(_ filePromiseProvider: NSFilePromiseProvider, writePromiseTo url: URL, completionHandler: @escaping (Error?) -> Void) {
        do {
            try item.export(to: url)
            completionHandler(nil)
        } catch { completionHandler(error) }
    }
}
