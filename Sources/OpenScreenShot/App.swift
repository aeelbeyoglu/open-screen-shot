import AppKit

@main enum OpenScreenShot {
    static let name = "Open Screen Shot"

    @MainActor static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        do {
            let delegate = try App(root: Library.location())
            app.delegate = delegate
            withExtendedLifetime(delegate) { app.run() }
        } catch { report(error) }
    }
}

@MainActor final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let library: Library
    let keys = Shortcuts()
    let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var preferences: Preferences
    var cards: [PreviewCard] = []
    var overflow: [UUID: CGDirectDisplayID] = [:]
    var pins: [Pin] = []
    var editors: [Editor] = []
    var players: [MovieReview] = []
    var lastDismissed: Capture?
    private var selector: Selection?
    private var previous: Region?
    private var recorder: Recorder?
    private var taking = false
    private var requestID = UUID()
    private var delay: Task<Void, Never>?
    private var delayMonitor: Any?
    private var cleanup: Timer?
    private var openedFile = false
    private var openedMenu = false
    private var shortcutWarning: String?
    lazy var handle: HandleItem = { [weak self] item, op in self?.act(on: item, op) }
    lazy var home = Home(library: library, run: { [weak self] in self?.run($0) }, handle: handle)

    init(root: URL) throws {
        preferences = try Preferences.read(at: root)
        // A development bundle may live on the Desktop. Do not enumerate its
        // history just to open the menu or use in-memory tools.
        library = try Library(root: root, days: preferences.days, loadHistoryOnLaunch: root.lastPathComponent != ".framepin")
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep this key stable so macOS remembers the menu bar position.
        status.autosaveName = "Framepin"
        status.button?.image = StatusMenu.mark
        status.button?.setAccessibilityLabel(OpenScreenShot.name)
        status.button?.toolTip = OpenScreenShot.name
        status.button?.imagePosition = .imageLeading
        let menu = NSMenu()
        menu.delegate = self
        status.menu = menu
        installMenu()
        keys.command = { [weak self] command in self?.run(command) }
        do { try keys.set(preferences.shortcutStyle) }
        catch { shortcutWarning = error.localizedDescription }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(lockScreen), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(lockScreen), name: NSWorkspace.willSleepNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(lockScreen),
            name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screenChange),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        cleanup = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.prune() }
        }
        Task {
            await offerRecovery()
            // Wait for the system status bar to lay out the new item. An
            // immediate click on first launch can anchor the menu at (0, 0).
            try? await Task.sleep(for: .milliseconds(250))
            if !openedMenu && !openedFile && players.isEmpty && !taking { showMenu() }
        }
    }

    func menuWillOpen(_ menu: NSMenu) { openedMenu = true }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        DispatchQueue.main.async { [weak self] in self?.showMenu() }
        return false
    }

    private func showMenu() {
        guard NSApp.modalWindow == nil, selector == nil else { return }
        status.button?.performClick(nil)
    }
    func application(_ sender: NSApplication, open urls: [URL]) {
        for url in urls where url.isFileURL { openedFile = true; openImage(url) }
    }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if let recorder { recorder.show(); return .terminateCancel }
        if (cards.contains { $0.item.isPrivate && !$0.item.delivered } || editors.contains { $0.canvas.dirty || $0.capture == nil }),
           alert("Discard unsaved work?", "Unsaved edits and private captures will be lost. Cancel to save them first.",
                 ["Discard and quit","Cancel"], style: .warning) != 0 { return .terminateCancel }
        return .terminateNow
    }
    func applicationWillTerminate(_ notification: Notification) {
        cleanup?.invalidate()
        try? library.cleanTemporary()
    }

    private func installMenu() {
        let main = NSMenu()
        let app = NSMenu()
        app.addItem(MenuAction("Settings…", key: ",") { [weak self] in self?.settings() })
        app.addItem(MenuAction("Quit \(OpenScreenShot.name)", key: "q") { NSApp.terminate(nil) })
        let file = NSMenu(title: "File")
        file.addItem(MenuAction("Open…", key: "o") { [weak self] in self?.run(.open) })
        file.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let edit = NSMenu(title: "Edit")
        for (title, key, action) in [("Undo","z","undo:"),("Redo","Z","redo:"),("Cut","x","cut:"),
                                     ("Copy","c","copy:"),("Paste","v","paste:"),("Select All","a","selectAll:")] {
            edit.addItem(withTitle: title, action: NSSelectorFromString(action), keyEquivalent: key)
        }
        for submenu in [app,file,edit] {
            let entry = NSMenuItem()
            main.addItem(entry)
            entry.submenu = submenu
        }
        NSApp.mainMenu = main
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.minimumWidth = 221
        func add(_ value: Command) {
            let item = StatusMenu.action(value.menuTitle, value.symbol) { [weak self] in self?.run(value) }
            keys.showShortcut(for: value, on: item)
            menu.addItem(item)
        }
        func alternate(_ title: String, _ symbol: String, perform: @escaping () -> Void) {
            let item = StatusMenu.action(title, symbol, perform: perform)
            item.keyEquivalentModifierMask = .option
            item.isAlternate = true
            menu.addItem(item)
        }
        StatusMenu.populate(menu, keys: keys, recorder: recorder, taking: taking,
            hasPrevious: previous?.screen != nil,
            run: { [weak self] in self?.run($0, screen: $1, after: $2) },
            cancel: { [weak self] in self?.cancel() })
        menu.addItem(.separator())
        add(.open)
        alternate(Command.paste.menuTitle, Command.paste.symbol) { [weak self] in self?.run(.paste) }
        add(.pinImage)
        alternate("Pin from Clipboard", "pin") { [weak self] in self?.paste(asPin: true) }
        if !pins.isEmpty {
            menu.addItem(StatusMenu.action("Unlock All Pins", "lock.open") { [weak self] in self?.pins.forEach { $0.panel.locked = false } })
            menu.addItem(StatusMenu.action("Close All Pins", "pin.slash") { [weak self] in self?.pins.forEach { $0.panel.close() } })
        }
        menu.addItem(.separator())
        add(.history)
        if lastDismissed != nil { add(.restore) }
        let privateCards = cards.filter { $0.item.isPrivate }
        if !privateCards.isEmpty {
            let menuItems = NSMenu(title: "Private previews")
            for card in privateCards {
                let item = card.item
                let title = item.title + " · " + item.created.formatted(date: .omitted, time: .standard)
                menuItems.addItem(MenuAction(title) { [weak self] in
                    guard let self else { return }
                    self.preview(item, screen: .pointed)
                    self.cards.first?.panel.orderFrontRegardless()
                })
            }
            let privateItem = NSMenuItem(title: "Private previews", action: nil, keyEquivalent: "")
            privateItem.submenu = menuItems
            menu.addItem(privateItem)
        }
        menu.addItem(.separator())
        menu.addItem(MenuAction("About \(OpenScreenShot.name)…") {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.orderFrontStandardAboutPanel(nil)
        })
        if let shortcutWarning {
            let warning = MenuAction("Shortcut Conflict…", "exclamationmark.triangle") { [weak self] in self?.settings() }
            warning.toolTip = shortcutWarning
            menu.addItem(warning)
        }
        menu.addItem(MenuAction("Settings…", key: ",") { [weak self] in self?.run(.settings) })
        menu.addItem(.separator())
        menu.addItem(MenuAction("Quit") { NSApp.terminate(nil) })
    }

    func run(_ command: Command, screen: NSScreen? = nil, after seconds: Int = 0, insertInto editor: Editor? = nil) {
        guard NSApp.modalWindow == nil else { return }
        switch command {
        case .history:
            do { try library.loadHistory() } catch { report(error); return }
            prune()
            home.panel.present()
            return
        case .clear: clear(); return
        case .open: importImage(); return
        case .paste: paste(); return
        case .pinImage: importImage(asPin: true); return
        case .settings: settings(); return
        case .restore:
            if let item = lastDismissed { preview(item, screen: .pointed) }
            return
        default: break
        }
        if let recorder { recorder.show(); return }
        guard !taking else { return }
        if command == .previous && previous?.screen == nil {
            _ = alert("Choose a new area", "The previous selection is unavailable or the display layout changed.")
        }
        guard ScreenSource.permission() else { return }
        let chosen = screen ?? NSScreen.pointed
        requestID = UUID()
        taking = true
        home.panel.orderOut(nil)
        if command == .previous, let area = previous, area.screen != nil {
            acquire(.display(area), mode: command)
        } else if command == .display, let chosen {
            let target = Target.display(Region(chosen, CGRect(origin: .zero, size: chosen.frame.size)))
            if seconds == 0 { acquire(target, mode: command) }
            else { countdown(seconds, target: target) }
        } else {
            let selection = Selection(command: command) { [weak self] target, image, mode in
                guard let self else { return }
                self.selector = nil
                if let target { self.acquire(target, mode: mode, frozen: image, insertInto: editor) }
                else { self.taking = false }
            }
            selector = selection
            Task {
                do { try await selection.start() }
                catch { selection.end(nil); report(error) }
            }
        }
    }

    private func countdown(_ seconds: Int, target: Target) {
        NSApp.activate(ignoringOtherApps: true)
        delayMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            if e.keyCode == 53 { self?.cancel(); return nil }
            return e
        }
        delay = Task {
            for remaining in (1...seconds).reversed() {
                status.button?.title = " \(remaining)s"
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
            endCountdown()
            acquire(target, mode: .display)
        }
    }
    private func endCountdown() {
        if let delayMonitor { NSEvent.removeMonitor(delayMonitor); self.delayMonitor = nil }
        delay = nil; status.button?.title = ""
    }
    private func cancel() {
        requestID = UUID()
        selector?.end(nil)
        delay?.cancel()
        endCountdown()
        taking = false
    }
    @objc private func lockScreen() {
        if taking { cancel() }
        recorder?.interrupt("Recording stopped when the session locked or went to sleep.")
    }
    @objc private func screenChange() {
        if taking { cancel() }
        pins.forEach { $0.keepVisible() }
        arrangeCards()
    }

    private func acquire(_ target: Target, mode: Command, frozen: CGImage? = nil, insertInto editor: Editor? = nil) {
        let id = requestID
        Task {
            guard id == requestID else { return }
            defer { if requestID == id { taking = false } }
            do {
                if mode == .record {
                    guard let options = try await RecordOptions.choose(for: target, historyOff: library.days == 0), taking, requestID == id else { return }
                    record(target, options: options)
                    return
                }
                let image: CGImage
                if let frozen {
                    if preferences.small, case let .display(area) = target {
                        image = try Raster.resize(frozen, width: Int(area.rect.width), height: Int(area.rect.height))
                    } else { image = frozen }
                } else {
                    image = try await ScreenSource.image(target, scaleDown: preferences.small && mode != .text, shadow: preferences.shadow)
                }
                guard taking, requestID == id else { return }
                if let editor {
                    // An inserted layer belongs to this document, including in a private edit.
                    guard editors.contains(where: { $0 === editor }) else { return }
                    try editor.canvas.insert(image)
                    editor.panel.present()
                    return
                }
                if case let .display(area) = target, mode != .display && mode != .discreet { previous = area }
                if mode == .text { await Recognition.review(image); return }
                let item: Capture
                do { item = try library.add(image, privateMode: mode == .discreet) }
                catch {
                    item = Capture(url: nil, image: image, privateMode: true)
                    report(Notice("History write failed. Save this preview manually.\n\(error.localizedDescription)"))
                }
                preview(item, screen: target.screen)
                if !item.isPrivate { automatic(item) }
            } catch { report(error) }
        }
    }
}

extension App {
    private func record(_ target: Target, options: RecordOptions) {
        let r = Recorder(target, options: options, root: options.privateMode ? library.temporary : library.recovery)
        recorder = r
        r.didChange = { [weak self] text in self?.status.button?.title = " \(text)" }
        r.didFinish = { [weak self, weak r] url, error in
            guard let self, let r else { return }
            self.recorder = nil
            self.status.button?.title = ""
            if let url {
                do {
                    try self.importMovie(url, privateMode: options.privateMode, screen: target.screen)
                    try? FileManager.default.removeItem(at: r.folder)
                } catch { report(error) }
            }
            if let error { report(error) }
        }
        r.start()
    }
    func importMovie(_ url: URL, privateMode: Bool, screen: NSScreen?) throws {
        let item = try library.addMovie(url, privateMode: privateMode)
        preview(item, screen: screen)
        review(item)
    }
    private func offerRecovery() async {
        guard FileManager.default.fileExists(atPath: library.recovery.path),
              let folders = try? FileManager.default.contentsOfDirectory(at: library.recovery, includingPropertiesForKeys: nil) else { return }
        for folder in folders where UUID(uuidString: folder.lastPathComponent) != nil {
            guard let segments = try? Movies.segments(folder), !segments.isEmpty else { continue }
            let choice = alert("Recover an interrupted recording?", "\(OpenScreenShot.name) found \(segments.count) local recording segment(s).", ["Recover", "Discard", "Later"])
            if choice == 0 {
                do {
                    let movie = try await Movies.combine(segments, in: folder)
                    try importMovie(movie, privateMode: library.days == 0, screen: .pointed)
                    try? FileManager.default.removeItem(at: folder)
                } catch {
                    if alert("Couldn’t recover the whole recording", error.localizedDescription, ["Show files", "Cancel"]) == 0 {
                        NSWorkspace.shared.activateFileViewerSelecting(segments)
                    }
                }
            } else if choice == 1 {
                do { try FileManager.default.removeItem(at: folder) } catch { report(error) }
            }
        }
    }

    func settings() {
        let options = [0,1,7,30]
        let days = popup(["Off", "24 hours", "7 days", "30 days"], index: options.firstIndex(of: preferences.days) ?? 1)
        let shortcuts = popup(Shortcuts.styles, index: keys.style)
        let copy = checkbox("Copy screenshots automatically", preferences.autoCopy)
        let auto = checkbox("Save screenshots to a folder…", preferences.autoSave != nil)
        let small = checkbox("Scale screenshots to 1×", preferences.small)
        let shadow = checkbox("Include window shadow", preferences.shadow)
        let controls = column([
            row([label("Keep history"),days]), copy,auto,small,shadow,
            row([label("Shortcut group"), shortcuts]),
            label("1 History  ·  2 Text  ·  3 Display  ·  4 Area",size: 12,color: .secondaryLabelColor),
            label("5 Window  ·  6 Record  ·  7 Private  ·  8 Repeat",size: 12,color: .secondaryLabelColor)
        ])
        if let shortcutWarning {
            controls.addArrangedSubview(label(shortcutWarning, size: 11, color: .systemOrange))
        }
        controls.frame.size = controls.fittingSize
        guard alert("\(OpenScreenShot.name) settings","Automatic actions are disabled for private captures. Shorter retention removes expired items from local history.",["Apply","Cancel"],accessory: controls) == 0 else { return }
        var new = preferences
        new.days = options[days.indexOfSelectedItem]
        new.autoCopy = copy.state == .on
        new.small = small.state == .on
        new.shadow = shadow.state == .on
        new.shortcutStyle = shortcuts.indexOfSelectedItem
        if auto.state == .on {
            let picker = NSOpenPanel()
            picker.canChooseFiles = false; picker.canChooseDirectories = true
            picker.canCreateDirectories = true
            picker.directoryURL = preferences.autoSave
            guard picker.runModal() == .OK, let directory = picker.url else { return }
            new.autoSave = directory
        } else { new.autoSave = nil }
        do { try library.loadHistory() } catch { report(error); return }
        if new.days == 0 && preferences.days > 0 && !library.entries.isEmpty {
            guard alert("Disable history?", "This removes recent items. Open items remain until closed. Exported files are kept.", ["Disable", "Cancel"]) == 0 else { return }
        }
        let old = keys.style
        do {
            try keys.set(new.shortcutStyle)
            try new.save(at: library.root)
            preferences = new
            shortcutWarning = nil
            library.days = new.days
            prune()
        } catch { try? keys.set(old); report(error) }
    }
}
