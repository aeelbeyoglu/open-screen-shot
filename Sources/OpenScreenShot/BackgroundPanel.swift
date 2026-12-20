import AppKit
import UniformTypeIdentifiers

/// The inspector works on the same undoable drawing as the tools. No files are linked by path.
final class BackgroundPanel: NSScrollView {
    private static let gradients = [
        [0xFE436F, 0x462D98, 0xFFBFC8], [0x18309F, 0x9B81F5, 0xFFB6DE], [0x050932, 0x1664C0, 0x6AF2FF],
        [0x17636B, 0x77DFCF, 0xFFF4AA], [0xFF79A1, 0xFE6164, 0xFFCE70],
        [0x8130EC, 0xF6AAD8, 0x0BDAEA], [0xEEEEED, 0xF8C9D0, 0xCBF9FC], [0x9AAEBF, 0xFAEFE6, 0xF3B891],
        [0x4175F7, 0x85E2FC, 0xAD95F5], [0x11072C, 0x3B1987, 0x97ADFF],
        [0x174D8D, 0xAECDF9, 0xFFD299], [0x8FC0E7, 0xC3C5E7, 0xF1B4CD], [0xBDA7FF, 0x85CAFF, 0xFFD0EF],
        [0x49214B, 0x853049, 0xF84140], [0x050528, 0x5941E9, 0xF5448A],
        [0x7471F7, 0xE5A4F7, 0xFFA9C6], [0xFF622E, 0xFFB947, 0xFFFCD7], [0x1485C1, 0xFD66AC, 0xFFDD68],
        [0x3F1850, 0xE82A66, 0xFFB388], [0xB066EE, 0xFB76BD, 0xFFC57F],
    ]
    private static let solids = [
        0x141414, 0xFFFFFF, 0xED394B, 0xF4822E, 0xF1BC27, 0x189957, 0x178EE4, 0x773CEF,
        0x383838, 0xEAEAEA, 0xFFBABD, 0xFFC780, 0xFFE391, 0xABF5C9, 0xA4DEFE, 0xD8BBFC,
    ]
    private static func rgb(_ value: Int) -> [CGFloat] {
        [16, 8, 0].map { CGFloat((value >> $0) & 255) / 255 }
    }
    private static let presetsKey = "EditorBackgroundPresets"
    private let presets = EditorButton("Presets…", hint: "Choose a saved background")
    private let savePreset = EditorButton("", "plus", hint: "Save background preset")
    private let content = NSStackView()
    private let none = EditorButton("None", hint: "Remove background")
    private let custom = NSColorWell()
    private let ratio = popup(["Auto", "1:1", "4:3", "3:2", "16:9", "9:16", "3:4"])
    private let ratios: [CGFloat] = [0, 1, 4 / 3, 3 / 2, 16 / 9, 9 / 16, 3 / 4]
    private var alignments: [NSButton] = []
    private var adjustments: [(NSSlider, NSTextField, WritableKeyPath<Backdrop, CGFloat>)] = []
    private var value: Backdrop?
    var onChange: ((Backdrop?) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        hasVerticalScroller = true
        autohidesScrollers = true
        drawsBackground = true
        backgroundColor = .editorWorkspace
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 11
        content.edgeInsets = NSEdgeInsets(top: 14, left: 15, bottom: 16, right: 15)
        func add(_ view: NSView) { content.addArrangedSubview(view) }
        func heading(_ title: String) { add(label(title, size: 12, weight: .medium, color: .secondaryLabelColor)) }
        presets.dropdown = true
        presets.invoke = { [weak self] in self?.showPresets() }
        savePreset.invoke = { [weak self] in self?.storePreset() }
        add(row([presets.size(184, 26), savePreset.size(28, 26)]))
        none.invoke = { [weak self] in self?.onChange?(nil) }
        add(none.size(220, 30))
        heading("Gradients")
        for i in 0..<4 {
            add(
                row(
                    (0..<5).map { j in
                        let colors = Self.gradients[i * 5 + j].map(Self.rgb)
                        let button = ActionButton("View", hint: "Gradient \(i*5+j+1)") { [weak self] in
                            self?.change {
                                $0.fill = .gradient
                                $0.colors = colors
                            }
                        }
                        button.title = ""
                        button.isBordered = false
                        button.imagePosition = .imageOnly
                        button.image = NSImage(size: CGSize(width: 36, height: 36), flipped: false) { rect in
                            NSBezierPath(roundedRect: rect, xRadius: 9, yRadius: 9).addClip()
                            NSGradient(colors: colors.map { NSColor(rgb: $0) })?.draw(in: rect, angle: -45)
                            return true
                        }
                        return button.size(36, 36)
                    }, gap: 10))
        }
        heading("Wallpaper")
        let upload = EditorButton("Choose…", hint: "Choose a wallpaper image") { [weak self] in self?.wallpaper() }
        let blur = EditorButton("Blurred", hint: "Blur the edited image behind itself") { [weak self] in
            self?.change { $0.fill = .blurred }
        }
        add(row([upload.size(106, 26), blur.size(106, 26)]))
        heading("Plain color")
        for i in 0..<2 {
            add(
                row(
                    (0..<8).map { j in
                        let rgb = Self.rgb(Self.solids[i * 8 + j])
                        let b = EditorButton("", hint: "Background color #\(String(Self.solids[i*8+j],radix:16))") {
                            [weak self] in
                            self?.change {
                                $0.fill = .solid
                                $0.colors[0] = rgb
                            }
                        }
                        b.face = .tool
                        b.swatch = NSColor(rgb: rgb)
                        return b.size(24, 20)
                    }, gap: 4))
        }
        custom.colorWellStyle = .minimal
        custom.supportsAlpha = false
        custom.target = self
        custom.action = #selector(customColor)
        custom.setAccessibilityLabel("Custom background color")
        add(
            row([
                custom.size(24, 24), label("Custom", size: 12),
                EditorButton("Transparent") { [weak self] in self?.change { $0.fill = .clear } }.size(112, 25),
            ]))
        add(line().size(220))
        func slider(_ name: String, _ key: WritableKeyPath<Backdrop, CGFloat>, _ maximum: Double) {
            let readout = label("0", size: 11, color: .secondaryLabelColor)
            readout.alignment = .right
            let control = NSSlider(value: 0, minValue: 0, maxValue: maximum, target: self, action: #selector(adjust(_:)))
            control.isContinuous = false
            control.setAccessibilityLabel(name)
            adjustments.append((control, readout, key))
            add(row([label(name, size: 12).size(54), control.size(116), readout.size(34)]))
        }
        slider("Padding", \.padding, 320)
        slider("Inset", \.inset, 80)
        slider("Shadow", \.shadow, 120)
        slider("Corners", \.radius, 140)
        let grid = column([], gap: 2)
        for i in 0..<3 {
            grid.addArrangedSubview(
                row(
                    (0..<3).map { j in
                        let n = i * 3 + j
                        let names = [
                            "Top left", "Top", "Top right", "Left", "Center", "Right", "Bottom left", "Bottom",
                            "Bottom right",
                        ]
                        let b = EditorButton("", "square.fill", hint: names[n]) { [weak self] in
                            self?.change { $0.alignment = n }
                        }
                        b.symbolSize = 7
                        b.setButtonType(.toggle)
                        alignments.append(b)
                        return b.size(22, 18)
                    }, gap: 3))
        }
        ratio.target = self
        ratio.action = #selector(changeRatio)
        ratio.setAccessibilityLabel("Background aspect ratio")
        add(
            row(
                [
                    column([label("Alignment", size: 12), grid], gap: 6),
                    column([label("Ratio", size: 12), ratio.size(108)], gap: 6),
                ], gap: 26))
        let document = FlippedStackHost()
        document.embed(content)
        document.frame.size = content.fittingSize
        documentView = document
        display(nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    private var saved: [String: Backdrop] {
        get {
            guard let data = UserDefaults.standard.data(forKey: Self.presetsKey),
                let decoded = try? PropertyListDecoder().decode([String: Backdrop].self, from: data)
            else { return [:] }
            return decoded.filter { (try? $0.value.validate()) != nil && $0.value.wallpaper == nil }
        }
        set { UserDefaults.standard.set(try? PropertyListEncoder().encode(newValue), forKey: Self.presetsKey) }
    }

    private func storePreset() {
        guard let value, value.wallpaper == nil else { return }
        let name = NSTextField(string: "")
        name.placeholderString = "Preset name"
        name.frame.size = CGSize(width: 230, height: 24)
        guard
            alert(
                "Save background preset", "Keep these settings for other screenshots.", ["Save", "Cancel"], accessory: name)
                == 0
        else { return }
        let key = name.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return }
        if saved[key] != nil && alert("Replace this preset?", key, ["Replace", "Cancel"]) != 0 { return }
        saved[key] = value
        display(value)
    }

    private func showPresets() {
        let menu = NSMenu(), remove = NSMenu()
        let current = saved
        for name in current.keys.sorted() {
            let item = MenuAction(name) { [weak self] in self?.onChange?(current[name]) }
            if value == current[name] { item.state = .on }
            menu.addItem(item)
            remove.addItem(
                MenuAction(name) { [weak self] in
                    guard let self, alert("Delete this preset?", name, ["Delete", "Cancel"]) == 0 else { return }
                    self.saved[name] = nil
                    self.display(self.value)
                })
        }
        if current.isEmpty {
            menu.addItem(.sectionHeader(title: "Choose a background and click + to save it."))
        } else {
            menu.addItem(.separator())
            menu.addItem(withTitle: "Delete Preset", action: nil, keyEquivalent: "").submenu = remove
        }
        menu.popUp(positioning: nil, at: CGPoint(x: 0, y: presets.bounds.height + 4), in: presets)
    }

    private func change(_ update: (inout Backdrop) -> Void) {
        var next = value ?? Backdrop()
        update(&next)
        if next.fill != .wallpaper { next.wallpaper = nil }
        onChange?(next)
    }
    private func wallpaper() {
        let picker = NSOpenPanel()
        picker.canChooseDirectories = false
        picker.allowedContentTypes = [.png, .jpeg, .heic, .webP, .tiff]
        guard picker.runModal() == .OK, let url = picker.url else { return }
        do {
            let photo = try EmbeddedImage(Raster.read(url))
            change {
                $0.fill = .wallpaper
                $0.wallpaper = photo
            }
        } catch { report(error) }
    }
    @objc private func adjust(_ sender: NSSlider) {
        guard let (_, _, key) = adjustments.first(where: { $0.0 === sender }) else { return }
        change { $0[keyPath: key] = sender.doubleValue.rounded() }
    }
    @objc private func customColor() {
        change {
            $0.fill = .solid
            $0.colors[0] = custom.color.rgb
        }
    }
    @objc private func changeRatio() { change { $0.ratio = ratios[ratio.indexOfSelectedItem] } }

    func display(_ value: Backdrop?) {
        self.value = value
        savePreset.isEnabled = value != nil && value?.wallpaper == nil
        savePreset.toolTip = value?.wallpaper != nil ? "Wallpaper files stay in the project" : "Save background preset"
        none.state = value == nil ? .on : .off
        for (slider, readout, key) in adjustments {
            let v = value?[keyPath: key] ?? 0
            slider.doubleValue = v
            readout.stringValue = String(Int(v))
        }
        ratio.selectItem(at: ratios.firstIndex(of: value?.ratio ?? 0) ?? 0)
        for (i, b) in alignments.enumerated() { b.state = i == (value?.alignment ?? 4) ? .on : .off }
    }
}
private final class FlippedStackHost: NSView {
    override var isFlipped: Bool { true }
}
