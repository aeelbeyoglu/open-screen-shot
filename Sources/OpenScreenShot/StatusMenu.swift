import AppKit

@MainActor enum StatusMenu {
    static let mark: NSImage = {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            let dark = NSAppearance.currentDrawing().bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            CaptureMark.draw(in: rect, dark: dark, highContrast: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast)
            return true
        }
        image.cacheMode = .never
        image.accessibilityDescription = OpenScreenShot.name
        return image
    }()

    // A shared canvas keeps narrow and wide symbols in the same menu column.
    static func glyph(_ symbol: String, title: String) -> NSImage? {
        guard let source = icon(symbol, title, 16) else { return nil }
        let glyph = NSImage(size: NSSize(width: 24, height: 24), flipped: false) { box in
            let scale = 20 / max(source.size.width, source.size.height)
            let destination = box.insetBy(dx: (box.width - source.size.width * scale) / 2,
                                          dy: (box.height - source.size.height * scale) / 2)
            NSGraphicsContext.saveGraphicsState()
            defer { NSGraphicsContext.restoreGraphicsState() }
            if symbol == "pin" {
                let rotation = NSAffineTransform()
                rotation.translateX(by: box.midX, yBy: box.midY)
                rotation.rotate(byDegrees: -38)
                rotation.translateX(by: -box.midX, yBy: -box.midY)
                rotation.concat()
            }
            source.draw(in: destination, from: .zero, operation: .sourceOver, fraction: 1)
            return true
        }
        glyph.isTemplate = true
        return glyph
    }

    static func action(_ title: String, _ symbol: String, perform: @escaping () -> Void) -> NSMenuItem {
        let item = MenuAction(title, action: perform)
        item.image = glyph(symbol, title: title)
        return item
    }

    static func submenu(_ title: String, _ symbol: String, in menu: NSMenu) -> NSMenu {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.image = glyph(symbol, title: title)
        let choices = NSMenu(title: title)
        item.submenu = choices
        menu.addItem(item)
        return choices
    }

    static func populate(_ menu: NSMenu, keys: Shortcuts, recorder: Recorder?, taking: Bool,
                         hasPrevious: Bool = false,
                         run: @escaping (Command, NSScreen?, Int) -> Void, cancel: @escaping () -> Void) {
        func add(_ command: Command, to parent: NSMenu) {
            let item = action(command.menuTitle, command.symbol) { run(command, nil, 0) }
            keys.showShortcut(for: command, on: item)
            parent.addItem(item)
        }
        if let recorder {
            menu.addItem(action("Show Recording Controls", "record.circle") { recorder.show() })
            let paused = recorder.phase == .paused
            menu.addItem(action(paused ? "Resume" : "Pause", paused ? "play.fill" : "pause.fill") { recorder.toggle() })
            menu.addItem(action("Stop Recording", "stop.fill") { recorder.stop() })
        } else if taking {
            menu.addItem(action("Cancel Capture", "xmark.circle", perform: cancel))
        } else {
            add(.picker, to: menu)
            add(.area, to: menu)
            if hasPrevious { add(.previous, to: menu) }
            add(.display, to: menu)
            add(.window, to: menu)
            let timer = submenu("Self-Timer", "timer", in: menu)
            for seconds in [3, 5, 10] {
                timer.addItem(MenuAction("Fullscreen in \(seconds) Seconds") { run(.display, nil, seconds) })
            }
            add(.text, to: menu)
            add(.record, to: menu)
            menu.addItem(.separator())
            let more = submenu("Capture Options", "slider.horizontal.3", in: menu)
            if !hasPrevious { add(.previous, to: more) }
            for command in [Command.freeze, .discreet] { add(command, to: more) }
            more.addItem(.separator())
            for screen in NSScreen.screens {
                more.addItem(MenuAction(screen.localizedName, "display") { run(.display, screen, 0) })
            }
        }
    }
}
