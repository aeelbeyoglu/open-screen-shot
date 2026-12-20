import AppKit

extension Editor {
    private var activeTool: Tool { canvas.selectedMark?.tool ?? canvas.tool }
    private var activeWeight: CGFloat { canvas.selectedMark?.width ?? canvas.weight }

    func configureStyles() {
        let host = NSViewController()
        host.view = NSView(frame: CGRect(x: 0, y: 0, width: 258, height: 48))
        host.view.embed(palette, 10)
        colors.contentViewController = host
        colors.behavior = .transient
        palette.onPick = { [weak self] color in
            guard let self else { return }
            self.canvas.applyStyle(color: color)
            if InkPalette.colors.contains(where: { $0.1 == color }) {
                self.colors.close()
                self.focusCanvas()
            }
        }
        for button in [tint, weight, options] { button.dropdown = true }
        tint.invoke = { [weak self] in
            guard let self else { return }
            self.focusCanvas()
            self.colors.show(relativeTo: self.tint.bounds, of: self.tint, preferredEdge: .maxY)
        }
        weight.invoke = { [weak self] in self?.weightMenu() }
        options.invoke = { [weak self] in self?.styleMenu() }
        intensity.isContinuous = false
        intensity.target = self
        intensity.action = #selector(strengthChanged)
    }

    func updateStyle() {
        let tool = activeTool
        tint.isHidden = !tool.usesInk
        if tool.usesInk {
            let ink = canvas.selectedMark?.ink ?? canvas.color
            tint.swatch = ink
            palette.display(ink)
            tint.needsDisplay = true
        } else {
            colors.close()
            palette.deactivate()
        }
        weight.isHidden = !tool.usesWeight
        if tool.usesWeight {
            let pixels = tool.pixels(for: activeWeight)
            let name = tool == .text ? "Text size" : tool == .step ? "Step diameter" : "Thickness"
            weight.toolTip = "\(name) · \(pixels.formatted()) px"
            weight.setAccessibilityLabel(weight.toolTip)
            let numeric = tool == .text || tool == .step
            weight.strokeWidth = numeric ? nil : activeWeight
            weight.font = .systemFont(ofSize: 12, weight: .medium)
            weight.title = numeric ? "\(Int(pixels))" + (tool == .text ? " pt" : " px") : ""
            weight.needsDisplay = true
        }

        let style = canvas.style
        let iconName: String
        let label: String
        switch tool {
        case .arrow:
            label = "Arrow style"
            switch style.arrow {
            case .standard: iconName = "arrow.down.left"
            case .fancy: iconName = "location.fill"
            case .double: iconName = "arrow.up.right.and.arrow.down.left"
            case .open: iconName = "arrow.down.left"
            case .curved: iconName = "arrow.uturn.left"
            }
        case .text:
            label = "Text style"
            iconName = "italic"
        case .step:
            label = "Counter settings"
            iconName = "1.circle.fill"
        case .pixelate, .blur, .cover:
            label = "Redaction style"
            iconName = tool.symbol
        case .spotlight:
            label = "Spotlight shape"
            iconName = style.ellipse ? "circle" : "rectangle"
        case .highlight, .marker:
            label = "Highlighter style"
            iconName = tool.symbol
        case .pen, .line:
            label = "Stroke style"
            iconName = style.dashed ? "line.diagonal" : "pencil.tip"
        case .box, .oval, .filled:
            label = "Shape style"
            iconName = tool.symbol
        default:
            label = ""
            iconName = ""
        }
        options.isHidden = label.isEmpty
        options.toolTip = label
        options.setAccessibilityLabel(label)
        options.image = label.isEmpty ? nil : icon(iconName, label)
        options.glyph = tool == .pixelate ? .pixelate : tool == .arrow && style.arrow == .standard ? .arrow : nil
        options.needsDisplay = true
        intensity.isHidden = ![.pixelate, .blur, .spotlight].contains(tool)
        if !intensity.isHidden {
            let spot = tool == .spotlight
            intensity.minValue = spot ? 5 : 2
            intensity.maxValue = spot ? 95 : 48
            intensity.doubleValue = spot ? style.opacity * 100 : activeWeight
            intensity.toolTip = spot ? "Dim surrounding area" : "Effect strength · Use Cover for sensitive information"
            intensity.setAccessibilityLabel(intensity.toolTip)
        }
    }

    @objc private func strengthChanged() {
        if activeTool == .spotlight {
            var style = canvas.style
            style.opacity = intensity.doubleValue / 100
            canvas.applyStyle(options: style)
        } else {
            canvas.applyStyle(weight: intensity.doubleValue.rounded())
        }
        focusCanvas()
    }

    func weightMenu() {
        let menu = NSMenu()
        let tool = activeTool
        var widths: [CGFloat]
        switch tool {
        case .text: widths = [12, 14, 16, 18, 20, 24, 28, 32, 36, 48, 64, 72, 96].map { $0 / 4.5 }
        case .step: widths = [3, 4, 5, 6, 8, 10, 12, 16]
        case .marker: widths = [8, 12, 16, 20, 24, 28, 36, 48, 64, 80]
        default: widths = [1, 2, 3, 4, 5, 6, 8, 10, 12, 16, 20]
        }
        if !widths.contains(activeWeight) {
            widths.append(activeWeight)
            widths.sort()
        }
        for value in widths {
            let size = tool.pixels(for: value)
            let item = MenuAction("\(size.formatted()) " + (tool == .text ? "pt" : "px")) { [weak self] in
                self?.canvas.applyStyle(weight: value)
            }
            if tool != .text && tool != .step {
                item.image = NSImage(size: NSSize(width: 36, height: 16), flipped: false) { rect in
                    let h = min(14, value)
                    NSColor.black.setFill()
                    NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: (16 - h) / 2), xRadius: h / 2, yRadius: h / 2).fill()
                    return true
                }
                item.image?.isTemplate = true
            }
            if value == activeWeight { item.state = .on }
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(
            MenuAction("Custom…") { [weak self] in
                guard let self else { return }
                let input = NSTextField(string: "\(Int(tool.pixels(for:self.activeWeight)))")
                input.frame.size = CGSize(width: 128, height: 24)
                let minValue = tool == .text ? 9 : 1
                guard
                    alert("Custom size", "Enter a size between \(minValue) and 512.", ["Apply", "Cancel"], accessory: input)
                        == 0,
                    (minValue...512).contains(input.integerValue)
                else { return }
                let factor: CGFloat = tool == .text ? 4.5 : tool == .step ? 8 : 1
                self.canvas.applyStyle(weight: CGFloat(input.integerValue) / factor)
            })
        showMenu(menu, from: weight)
    }

    func styleMenu() {
        let menu = NSMenu()
        let tool = activeTool, style = canvas.style
        func choice(_ name: String, _ checked: Bool, symbol: String? = nil, action: @escaping () -> Void) {
            let item = MenuAction(name, symbol, action: action)
            if checked { item.state = .on }
            menu.addItem(item)
        }
        func toggle(_ name: String, _ key: WritableKeyPath<MarkStyle, Bool>) {
            choice(name, style[keyPath: key]) { [weak self] in
                var next = style
                next[keyPath: key].toggle()
                self?.canvas.applyStyle(options: next)
            }
        }
        switch tool {
        case .arrow:
            for option in ArrowStyle.allCases {
                choice(option.rawValue, option == style.arrow) { [weak self] in
                    var next = style
                    next.arrow = option
                    self?.canvas.applyStyle(options: next)
                }
            }
        case .pixelate, .blur, .cover:
            for kind in [Tool.pixelate, .blur, .cover] {
                choice(kind == .cover ? "Cover · Opaque black" : kind.rawValue, tool == kind, symbol: kind.symbol) {
                    [weak self] in
                    self?.canvas.chooseVariant(kind)
                }
            }
            menu.addItem(.separator())
            menu.addItem(.sectionHeader(title: "Use Cover for sensitive details"))
        case .spotlight:
            for ellipse in [false, true] {
                choice(ellipse ? "Ellipse" : "Rectangle", style.ellipse == ellipse, symbol: ellipse ? "circle" : "rectangle")
                { [weak self] in
                    var next = style
                    next.ellipse = ellipse
                    self?.canvas.applyStyle(options: next)
                }
            }
        case .step:
            toggle("Square", \.square)
            toggle("Outline", \.outline)
            menu.addItem(.separator())
            for letters in [false, true] {
                choice(letters ? "A, B, C…" : "1, 2, 3…", canvas.alphabetic == letters) { [weak self] in
                    self?.canvas.alphabetic = letters
                    self?.canvas.setCounter(1)
                }
            }
            menu.addItem(
                MenuAction(canvas.selectedMark == nil ? "Start at…" : "Change number…") { [weak self] in
                    guard let self else { return }
                    let field = NSTextField(string: "1")
                    field.frame.size = CGSize(width: 130, height: 24)
                    if alert("Counter", "Choose a number from 1 to 999.", ["Apply", "Cancel"], accessory: field) == 0,
                        (1...999).contains(field.integerValue)
                    {
                        self.canvas.setCounter(field.integerValue)
                    }
                })
        case .text:
            toggle("Bold", \.bold)
            toggle("Italic", \.italic)
            toggle("Background", \.label)
            menu.addItem(.separator())
            for name in ["System", "Helvetica", "Avenir", "Georgia", "Menlo", "Times New Roman"] {
                let family = name == "System" ? nil : name
                choice(name, style.fontName == family) { [weak self] in
                    var next = style
                    next.fontName = family
                    self?.canvas.applyStyle(options: next)
                }
            }
        case .marker, .highlight:
            if canvas.selectedMark == nil {
                for kind in [Tool.marker, .highlight] {
                    choice(kind == .marker ? "Freehand" : "Rectangle", tool == kind) { [weak self] in
                        self?.canvas.tool = kind
                    }
                }
                menu.addItem(.separator())
            }
            for percent in [20, 35, 50, 70] {
                let opacity = CGFloat(percent) / 100
                choice("\(percent)% opacity", style.opacity == opacity) { [weak self] in
                    var next = style
                    next.opacity = opacity
                    self?.canvas.applyStyle(options: next)
                }
            }
        case .line, .pen, .box, .oval, .filled:
            if tool == .oval || tool == .box { toggle("Filled", \.solid) }
            if tool == .box || tool == .filled { toggle("Rounded corners", \.rounded) }
            if tool != .filled && !style.solid { toggle("Dashed", \.dashed) }
        default: return
        }
        showMenu(menu, from: options)
    }
}
