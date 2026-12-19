import AppKit
import AVFoundation

enum Command: String, CaseIterable {
    case picker = "All-In-One", pinImage = "Pin to the Screen…"
    case area = "Area", window = "Window", display = "Display", text = "Text", record = "Record"
    case previous = "Repeat area", freeze = "Freeze area", discreet = "Private area"
    case history = "History", open = "Open image…", paste = "Paste image", settings = "Settings…"
    case clear = "Clear history", restore = "Restore last preview"

    var menuTitle: String {
        switch self {
        case .area: return "Capture Area"
        case .window: return "Capture Window"
        case .display: return "Capture Fullscreen"
        case .text: return "Capture Text (OCR)"
        case .record: return "Record Screen"
        case .previous: return "Capture Previous Area"
        case .freeze: return "Freeze Screen"
        case .discreet: return "Private Capture"
        case .history: return "Capture History…"
        case .open: return "Open…"
        case .paste: return "Open from Clipboard"
        case .restore: return "Restore Last Preview"
        default: return rawValue
        }
    }

    var symbol: String {
        switch self {
        case .picker: return "1.circle"
        case .pinImage: return "pin"
        case .area: return "viewfinder"
        case .window: return "macwindow"
        case .display: return "display"
        case .text: return "textformat"
        case .record: return "video"
        case .previous: return "arrow.counterclockwise"
        case .freeze: return "snowflake"
        case .discreet: return "lock"
        case .history: return "clock.arrow.circlepath"
        case .open: return "pencil"
        case .paste: return "doc.on.clipboard"
        case .settings: return "gearshape"
        case .clear: return "trash"
        case .restore: return "arrow.uturn.left"
        }
    }
}

@MainActor final class Home: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    let panel = makeWindow("Capture History", width: 740, height: 484)
    private let table = NSTableView()
    private let segmented = NSSegmentedControl(labels: ["All", "Images", "Movies"], trackingMode: .selectOne, target: nil, action: nil)
    private let count = label("", size: 13, weight: .medium, color: .secondaryLabelColor)
    private let info = label("", size: 12, color: .secondaryLabelColor)
    private let empty = NSStackView()
    private let emptyTitle = label("Ready for your first capture", size: 18, weight: .semibold)
    private let hint = label("", size: 13, color: .secondaryLabelColor)
    private let library: Library
    private let run: (Command) -> Void
    private let handle: HandleItem
    private var visible: [Capture] = []

    init(library: Library, run: @escaping (Command) -> Void, handle: @escaping HandleItem) {
        self.library = library
        self.run = run
        self.handle = handle
        super.init()
        panel.minSize = NSSize(width: 680, height: 440)
        panel.setFrameAutosaveName("Framepin History")
        segmented.selectedSegment = 0
        segmented.target = self
        segmented.action = #selector(filterChanged)
        let section = row([segmented, count, spacer(),
                           ActionButton("Open", "folder") { run(.open) },
                           ActionButton("Paste", Command.paste.symbol) { run(.paste) },
                           ActionButton("Capture", Command.area.symbol) { run(.picker) }.glass()])
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        let col = NSTableColumn(identifier: .init("captures"))
        col.resizingMask = .autoresizingMask
        table.addTableColumn(col)
        table.headerView = nil
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.rowHeight = 78
        table.intercellSpacing = NSSize(width: 0, height: 2)
        table.style = .plain
        table.backgroundColor = .clear
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(openRow)
        table.setAccessibilityLabel("Local capture history")
        scroll.documentView = table
        let area = NSView()
        area.heightAnchor.constraint(greaterThanOrEqualToConstant: 160).isActive = true
        area.embed(scroll)
        let iconView = NSImageView(image: icon("photo.on.rectangle.angled", "Captures", 44)!)
        iconView.contentTintColor = .captureAccentInk
        empty.orientation = .vertical
        empty.alignment = .centerX
        empty.spacing = 10
        [iconView, emptyTitle, hint, ActionButton("Capture an area", "crop") { run(.area) }.primary()].forEach(empty.addArrangedSubview)
        area.addSubview(empty)
        empty.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([empty.centerXAnchor.constraint(equalTo: area.centerXAnchor),
                                     empty.centerYAnchor.constraint(equalTo: area.centerYAnchor)])
        let footer = row([info, spacer(), ActionButton("Private capture", Command.discreet.symbol) { run(.discreet) },
                          ActionButton("", "trash", hint: "Clear history") { run(.clear) }])
        panelBody([section, line(), area, line(), footer], in: panel.contentView!, margin: 16, gap: 12)
        refresh()
    }

    @objc private func filterChanged() { refresh() }
    @objc private func openRow() {
        if visible.indices.contains(table.clickedRow) { handle(visible[table.clickedRow], .edit) }
    }
    func refresh() {
        let filter = segmented.selectedSegment
        visible = library.entries.filter { filter == 0 || $0.movie == (filter == 2) }
        count.stringValue = "\(visible.count) \(visible.count == 1 ? "item" : "items")"
        info.stringValue = library.days == 0 ? "History off · unsaved previews stay open" :
            "Stored on this Mac for \(library.days == 1 ? "24 hours" : "\(library.days) days")"
        empty.isHidden = !visible.isEmpty
        emptyTitle.stringValue = filter != 0 ? "Nothing in this filter" : "Ready for your first capture"
        hint.stringValue = library.days == 0 ? "Turn on history in Settings to keep recent captures." :
            "Take a screenshot or record your screen from the \(OpenScreenShot.name) menu."
        table.reloadData()
    }
    func numberOfRows(in tableView: NSTableView) -> Int { visible.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row index: Int) -> NSView? {
        let item = visible[index]
        let action = handle
        let image = DragImage()
        image.item = item
        image.imageScaling = .scaleProportionallyUpOrDown
        image.image = item.thumbnail() ?? icon("play.rectangle.fill", "Recording", 30)
        image.onClick = { action(item, .edit) }
        image.wantsLayer = true
        image.layer?.cornerRadius = 6
        image.layer?.masksToBounds = true
        if item.movie, item.preview == nil, let url = item.url {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.maximumSize = CGSize(width: 300, height: 180)
            generator.appliesPreferredTrackTransform = true
            Task { @MainActor [weak image] in
                guard let (frame, _) = try? await generator.image(at: .zero) else { return }
                item.preview = frame.displayImage
                image?.image = item.preview
            }
        }
        let displayDate = item.created.formatted(date: .abbreviated, time: .standard)
        let title = column([label(item.title, size: 14, weight: .semibold), label(displayDate, size: 12, color: .secondaryLabelColor)], gap: 4)
        var views: [NSView] = [image.size(94, 60), title, spacer(),
                               ActionButton(item.movie ? "Review" : "Edit", item.movie ? "play" : "pencil") { action(item, .edit) }]
        if !item.movie {
            views += [ActionButton("", "text.viewfinder", hint: "Recognize text") { action(item, .text) },
                      ActionButton("", "pin", hint: "Pin") { action(item, .pin) },
                      ActionButton("", "doc.on.doc", hint: "Copy") { action(item, .copy) }]
        }
        views += [ActionButton("", "square.and.arrow.down", hint: "Save as") { action(item, .save) },
                  ActionButton("", "trash", hint: "Remove from history") { action(item, .remove) }]
        let cell = NSTableCellView()
        cell.embed(row(views), 6)
        return cell
    }
}
