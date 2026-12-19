import AppKit

/// The same control strip is used for All-In-One and Record Screen.
final class CaptureBar: NSView {
    private static let sources: [Command] = [.area, .window, .display]
    private static let actions: [Command] = [.area, .text, .record]
    private let sources = NSSegmentedControl()
    private let actions = NSSegmentedControl()
    private let confirm = ActionButton("Capture") {}
    private let sizeButton = ActionButton("", "ruler", hint: "Set dimensions (N)") {}
    private weak var selection: SelectionView?

    init(selection: SelectionView) {
        self.selection = selection
        super.init(frame: .zero)
        configure(sources, labels: ["Area", "Window", "Screen"], commands: Self.sources)
        configure(actions, labels: ["Image", "Text", "Video"], commands: Self.actions)
        let cancel = ActionButton("", "xmark", hint: "Cancel (Esc)") { [weak selection] in selection?.owner?.end(nil) }
        sizeButton.invoke = { [weak selection] in selection?.chooseSize() }
        confirm.invoke = { [weak selection] in selection?.accept() }
        confirm.bezelColor = .captureAction
        confirm.size(100)
        let strip = row([cancel, sources, sizeButton, NSBox.separatorView(), actions, confirm], gap: 10)
        let padded = NSView()
        padded.embed(strip, 12)
        embed(ControlSurface.group(padded, radius: 18, floating: true))
        setFrameSize(fittingSize)
    }
    required init?(coder: NSCoder) { fatalError() }

    private func configure(_ control: NSSegmentedControl, labels: [String], commands: [Command]) {
        control.segmentCount = commands.count
        control.segmentStyle = .rounded
        control.trackingMode = .selectOne
        for (index, command) in commands.enumerated() {
            let symbol = control === actions && command == .area ? "camera" : command.symbol
            control.setImage(icon(symbol, labels[index], 13), forSegment: index)
            control.setLabel(labels[index], forSegment: index)
            control.setToolTip(command.menuTitle, forSegment: index)
        }
        control.setAccessibilityLabel(control === sources ? "Capture source" : "Output")
        control.target = self
        control.action = #selector(changed(_:))
    }

    @objc private func changed(_ sender: NSSegmentedControl) {
        guard sender.selectedSegment >= 0, let selection else { return }
        selection.window?.makeKey()
        if sender === sources { selection.owner?.chooseSource(Self.sources[sender.selectedSegment]) }
        else { selection.owner?.chooseAction(Self.actions[sender.selectedSegment]) }
    }

    func update(source: Command, action: Command, ready: Bool) {
        sources.selectedSegment = Self.sources.firstIndex(of: source) ?? 0
        actions.selectedSegment = Self.actions.firstIndex(of: action) ?? 0
        sizeButton.isEnabled = source == .area
        confirm.title = action == .record ? "Continue…" : (action == .text ? "Read Text" : "Capture")
        confirm.setAccessibilityLabel(confirm.title)
        confirm.toolTip = confirm.title + " (Return)"
        confirm.isEnabled = ready
    }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .arrow) }
}

private extension NSBox {
    static func separatorView() -> NSView {
        let separator = NSBox()
        separator.boxType = .separator
        return separator.size(1, 22)
    }
}
