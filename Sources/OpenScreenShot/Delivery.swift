import AppKit
import UniformTypeIdentifiers

extension App {
    func preview(_ item: Capture, screen: NSScreen?) {
        closeCard(item)
        let card = PreviewCard(item, screen: screen) { [weak self] capture, action in
            self?.act(on: capture, action, fromPreview: true)
        }
        cards.insert(card, at: 0)
        arrangeCards()
        prune()
    }

    func arrangeCards() {
        let screens = NSScreen.screens
        guard let main = NSScreen.main else { return }
        let groups = Dictionary(grouping: cards) { card in
            screens.first(where: { $0.displayID == card.displayID })?.displayID ?? main.displayID
        }
        overflow = overflow.filter { groups[$0.value] != nil }
        for screen in screens {
            guard let stack = groups[screen.displayID] else { continue }
            let frame = screen.visibleFrame
            let bottom = max(frame.minY + 16, screen.frame.minY + 100)
            let step = PreviewCard.size.height + 10
            let capacity = max(1, Int((frame.maxY - bottom) / step))
            let visible = stack.prefix(capacity)
            // History owns older captures. Only private items need a hidden card to
            // stay reachable from the menu when they no longer fit on this screen.
            for card in stack.dropFirst(capacity) {
                card.close()
                if !card.item.isPrivate {
                    overflow[card.item.id] = screen.displayID
                    card.item.preview = nil
                }
            }
            let count = overflow.values.filter { $0 == screen.displayID }.count
            for (index, card) in visible.reversed().enumerated() {
                card.showOverflow(card === stack.first ? count : 0)
                card.show(at: CGPoint(x: frame.minX + 40, y: bottom + CGFloat(index) * step))
            }
        }
        cards.removeAll { overflow[$0.item.id] != nil }
    }

    func closeCard(_ item: Capture) {
        overflow[item.id] = nil
        for card in cards where card.item === item { card.close() }
        cards.removeAll { $0.item === item }
        arrangeCards()
    }

    private var held: Set<UUID> {
        Set(cards.map { $0.item.id } + pins.map { $0.item.id } +
            editors.compactMap { $0.capture?.id } + players.map { $0.item.id })
    }
    func prune() {
        do { try library.prune(keeping: held) } catch { report(error) }
        if !overflow.isEmpty {
            let retained = Set(library.entries.map(\.id))
            let count = overflow.count
            overflow = overflow.filter { retained.contains($0.key) }
            if overflow.count != count { arrangeCards() }
        }
        if let lastDismissed, !library.entries.contains(where: { $0 === lastDismissed }) { self.lastDismissed = nil }
        home.refresh()
    }

    func clear() {
        guard !library.entries.isEmpty else { return }
        guard alert("Clear recent captures?", "This clears the local history. Separate exports are kept. Close any open editors, players or pins first.", ["Clear", "Cancel"], style: .warning) == 0 else { return }
        let open = Set(editors.compactMap { $0.capture?.id } + pins.map { $0.item.id } + players.map { $0.item.id })
        do {
            for item in library.entries where !open.contains(item.id) {
                closeCard(item)
                try library.remove(item)
            }
        } catch { report(error) }
        prune()
    }

    func automatic(_ item: Capture) {
        do {
            if preferences.autoCopy { try Raster.copy(item.image()); item.delivered = true }
            if let folder = preferences.autoSave {
                let data = try Raster.encode(item.image())
                try Self.writeUnique(data, to: folder, name: Capture.filename(item.title, date: item.created))
                item.delivered = true
            }
        } catch {
            report(error)
        }
    }

    nonisolated static func writeUnique(_ data: Data, to folder: URL, name: String) throws {
        for count in 1...10000 {
            let suffix = count == 1 ? "" : " (\(count))"
            let path = folder.appendingPathComponent(name + suffix + ".png")
            do { try data.write(to: path, options: .withoutOverwriting); return }
            catch let error as CocoaError where error.code == .fileWriteFileExists { continue }
        }
        throw Notice("Choose a different name or destination.")
    }

    func act(on item: Capture, _ action: ItemAction, fromPreview: Bool = false) {
        do {
            switch action {
            case .copy:
                try Raster.copy(item.image())
                item.delivered = true
                if fromPreview { act(on: item, .dismiss) }
            case .save:
                if fromPreview && !item.movie && !NSEvent.modifierFlags.contains(.option),
                   let folder = preferences.autoSave ?? FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first {
                    try Self.writeUnique(Raster.encode(item.image()), to: folder, name: Capture.filename(item.title, date: item.created))
                    item.delivered = true
                } else if try !save(item) { return }
                if fromPreview { act(on: item, .dismiss) }
            case .text:
                let pixels = try item.image()
                Task { await Recognition.review(pixels) }
            case .edit:
                if item.movie { review(item) }
                else if let editor = editors.first(where: { $0.capture === item }) { editor.panel.present() }
                else { edit(try item.image(), capture: item) }
            case .pin:
                try pin(item)
                if fromPreview && !item.isPrivate { act(on: item, .dismiss) }
            case .dismiss:
                if item.isPrivate && !item.delivered {
                    let response = alert("Keep this private capture?", "This preview isn’t stored in History.", ["Save", "Discard", "Cancel"])
                    if response == 2 { return }
                    if response == 0, try !save(item) { return }
                }
                if !item.isPrivate { lastDismissed = item }
                closeCard(item)
                if item.isPrivate && item.movie && !held.contains(item.id) { try library.remove(item) }
            case .remove:
                guard !editors.contains(where: { $0.capture === item }),
                      !players.contains(where: { $0.item === item }), !pins.contains(where: { $0.item === item }) else {
                    throw Notice("Close this item’s editor, review or pin before removing it.")
                }
                guard alert("Remove this capture?", "Only the copy in History will be removed.", ["Remove", "Cancel"]) == 0 else { return }
                closeCard(item)
                try library.remove(item)
                prune()
            }
        } catch { report(error) }
    }

    private func save(_ item: Capture) throws -> Bool {
        if item.movie {
            guard let url = savePanel(item.name, type: .mpeg4Movie) else { return false }
            try item.export(to: url)
        } else {
            guard try saveImage(item.image(), name: item.name) else { return false }
            item.delivered = true
        }
        return true
    }

    private func saveImage(_ image: CGImage, name: String) throws -> Bool {
        let panel = NSSavePanel()
        panel.title = "Save image"
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [.png, .jpeg]
        panel.isExtensionHidden = false
        let quality = NSSlider(value: 0.9, minValue: 0.1, maxValue: 1, target: nil, action: nil)
        quality.setAccessibilityLabel("JPEG quality")
        let bg = popup(["White","Black"])
        let extra = column([label("Use .png for transparency or .jpg for JPEG."), row([label("JPEG quality"), quality.size(125), bg])])
        extra.frame.size = extra.fittingSize
        panel.accessoryView = extra
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        let jpeg = ["jpeg", "jpg"].contains(url.pathExtension.lowercased())
        let encoded = try Raster.encode(image, jpegQuality: jpeg ? quality.doubleValue : nil, dark: bg.indexOfSelectedItem == 1)
        try encoded.write(to: url, options: .atomic)
        return true
    }

    func pin(_ item: Capture) throws {
        let pin = Pin(item, image: try item.image(), handle: handle)
        pin.onClose = { [weak self, weak pin] in self?.pins.removeAll { $0 === pin } }
        pins.append(pin)
    }

    func review(_ item: Capture) {
        guard let url = item.url else { return }
        if let review = players.first(where: { $0.item === item }) { review.panel.present(); return }
        let player = MovieReview(item, url: url)
        player.onClose = { [weak self, weak player] in
            guard let self else { return }
            self.players.removeAll { $0 === player }
            if item.isPrivate && !self.held.contains(item.id) { try? self.library.remove(item) }
        }
        player.onTrim = { [weak self] url in try self?.importMovie(url, privateMode: item.isPrivate, screen: .pointed) }
        players.append(player)
        player.panel.present()
    }

    func importImage(asPin: Bool = false) {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.png, .jpeg]
        if asPin {
            p.title = "Pin to the Screen"
            p.prompt = "Pin"
        } else {
            p.allowedContentTypes += Project.readableExtensions.compactMap { UTType(filenameExtension: $0) }
        }
        p.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)
        guard p.runModal() == .OK, let url = p.url else { return }
        if asPin {
            do { try pin(Capture(url: nil, image: Raster.read(url), privateMode: true)) }
            catch { report(error) }
        } else { openImage(url) }
    }
    func openImage(_ url: URL) {
        do {
            if let (image, state) = try Project.openIfProject(url) {
                edit(image, state: state)
            } else { edit(try Raster.read(url)) }
        } catch { report(error) }
    }

    func paste(asPin: Bool = false) {
        guard let ns = NSImage(pasteboard: .general), let image = ns.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { report(Notice("Copy an image first, then try Paste.")); return }
        if asPin {
            do { try pin(Capture(url: nil, image: image, privateMode: true)) }
            catch { report(error) }
        } else { edit(image) }
    }

    func edit(_ image: CGImage, state: Drawing? = nil, capture: Capture? = nil) {
        let editor = Editor(image: image, state: state, capture: capture)
        editor.onCapture = { [weak self, weak editor] in
            guard let editor else { return }
            self?.run(.area, insertInto: editor)
        }
        editor.onClose = { [weak self, weak editor] in self?.editors.removeAll { $0 === editor } }
        editor.onCommit = { [weak self] output, action in
            guard let self else { return false }
            if action == "ocr" { Task { await Recognition.review(output) }; return false }
            do {
                if action == "save", !(try self.saveImage(output, name: capture?.name ?? "Markup.png")) { return false }
                let item: Capture
                if let capture {
                    try capture.replace(with: output)
                    self.closeCard(capture)
                    self.pins.filter { $0.item === capture }.forEach { $0.panel.close() }
                    item = capture
                } else { item = try self.library.add(output) }
                if action == "copy" { try Raster.copy(output) }
                item.delivered = action == "copy" || action == "save"
                if action == "pin" { try self.pin(item) }
                if action == "done" || (item.isPrivate && !item.delivered) { self.preview(item, screen: .pointed) }
                self.prune()
                return true
            } catch { report(error); return false }
        }
        editors.append(editor)
        editor.show()
    }
}
