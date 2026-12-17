import AppKit
import ScreenCaptureKit

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
    static var pointed: NSScreen? { screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? main }
}

struct Region: Equatable {
    let display: CGDirectDisplayID
    let bounds: CGRect
    let scale: CGFloat
    let rect: CGRect  // Display-local points, top-left origin.

    @MainActor init(_ screen: NSScreen, _ rect: CGRect) {
        display = screen.displayID
        bounds = screen.frame
        scale = screen.backingScaleFactor
        self.rect = rect
    }

    @MainActor var screen: NSScreen? {
        NSScreen.screens.first { $0.displayID == display && $0.frame == bounds && $0.backingScaleFactor == scale }
    }

    static func clip(_ a: CGPoint, _ b: CGPoint, in bounds: CGRect, aspect: CGFloat? = nil) -> CGRect {
        if let ratio = aspect, ratio > 0 {
            let dx = min(max(bounds.minX, b.x), bounds.maxX) - a.x
            let dy = min(max(bounds.minY, b.y), bounds.maxY) - a.y
            let width = min(abs(dx), abs(dy) * ratio)
            let corner = CGPoint(x: a.x + (dx < 0 ? -width : width), y: a.y + (dy < 0 ? -width : width) / ratio)
            return clip(a, corner, in: bounds)
        }
        return CGRect(x: a.x.rounded(), y: a.y.rounded(), width: b.x.rounded() - a.x.rounded(),
               height: b.y.rounded() - a.y.rounded()).standardized.intersection(bounds)
    }

    static func pixels(for rect: CGRect, scale: CGFloat) -> CGRect {
        CGRect(x: (rect.minX * scale).rounded(), y: (rect.minY * scale).rounded(),
               width: (rect.width * scale).rounded(), height: (rect.height * scale).rounded())
    }
}

enum Target {
    case display(Region)
    case window(CGWindowID, pid_t, CGDirectDisplayID)

    @MainActor var screen: NSScreen? {
        switch self {
        case .display(let region): return region.screen
        case .window(_, _, let id): return NSScreen.screens.first { $0.displayID == id }
        }
    }
}

@MainActor enum ScreenSource {
    // SCStreamConfiguration.backgroundColor is unretained until ScreenCaptureKit copies
    // the configuration. Still images use its default transparent background.
    private static let recordingBackground = CGColor(gray: 0, alpha: 1)

    static func permission() -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        if alert("Allow screen capture", "\(OpenScreenShot.name) needs macOS screen access for screenshots, text capture and recording. You can still edit local images without access.", ["Continue", "Cancel"]) != 0 { return false }
        if CGRequestScreenCaptureAccess() { return true }
        let choice = alert("Screen access is off", "Enable \(OpenScreenShot.name) in Privacy & Security → Screen & System Audio Recording. macOS may ask you to quit and reopen \(OpenScreenShot.name).", ["Open Settings", "Retry", "Cancel"])
        if choice == 0, let link = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(link)
        }
        return choice == 1 && CGPreflightScreenCaptureAccess()
    }

    static func content() async throws -> SCShareableContent {
        try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
    }

    static func prepare(_ target: Target, video: Bool = false, scaleDown: Bool = false,
                        shadow: Bool = false, contentList: SCShareableContent? = nil) async throws -> (SCContentFilter, SCStreamConfiguration) {
        let list: SCShareableContent
        if let contentList { list = contentList } else { list = try await content() }
        let filter: SCContentFilter
        let config = SCStreamConfiguration()
        let size: CGSize
        switch target {
        case let .display(region):
            guard region.screen != nil, let display = list.displays.first(where: { $0.displayID == region.display }),
                  CGRect(origin: .zero, size: region.bounds.size).contains(region.rect), !region.rect.isEmpty
            else { throw Notice("Display layout changed. Select a new area.") }
            let excluded = list.applications.filter { $0.processID == getpid() }
            if !excluded.isEmpty {
                filter = SCContentFilter(display: display, excludingApplications: excluded, exceptingWindows: [])
            } else {
                filter = SCContentFilter(display: display, excludingWindows: list.windows.filter { $0.owningApplication?.processID == getpid() })
            }
            config.sourceRect = region.rect
            size = region.rect.size
        case let .window(number, pid, _):
            guard let window = list.windows.first(where: { $0.windowID == number && $0.owningApplication?.processID == pid }),
                  pid != getpid() else { throw Notice("The window closed or is no longer visible. Select it again.") }
            filter = SCContentFilter(desktopIndependentWindow: window)
            size = filter.contentRect.size
            config.ignoreShadowsSingleWindow = video || !shadow
            config.shouldBeOpaque = video
            if video { config.backgroundColor = recordingBackground }
        }
        let scale: CGFloat = scaleDown ? 1 : max(1, CGFloat(filter.pointPixelScale))
        let native = CGSize(width: size.width * scale, height: size.height * scale)
        guard native.width >= 1, native.height >= 1 else { throw Notice("The selected area is empty.") }
        let output = video ? videoSize(native) : native
        config.width = Int(output.width.rounded())
        config.height = Int(output.height.rounded())
        config.showsCursor = video
        config.scalesToFit = true
        config.preservesAspectRatio = true
        return (filter, config)
    }

    nonisolated static func videoSize(_ native: CGSize) -> CGSize {
        let scale = min(1, 1920 / native.width, 1080 / native.height)
        return CGSize(width: max(2, ceil(native.width * scale / 2) * 2),
                      height: max(2, ceil(native.height * scale / 2) * 2))
    }

    static func image(_ target: Target, scaleDown: Bool = false, shadow: Bool = false,
                      contentList: SCShareableContent? = nil) async throws -> CGImage {
        let (filter, config) = try await prepare(target, scaleDown: scaleDown, shadow: shadow, contentList: contentList)
        return try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    }
}

final class SelectionWindow: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor final class Selection {
    private var overlays: [SelectionWindow] = []
    private var monitor: Any?
    private var available: [SCWindow] = []
    private var frozen: [CGDirectDisplayID: CGImage] = [:]
    private(set) var source: Command
    private(set) var action: Command
    let showsTools: Bool
    let directArea: Bool
    private let confirmed: (Target?, CGImage?, Command) -> Void
    private var finished = false

    init(command: Command, confirmed: @escaping (Target?, CGImage?, Command) -> Void) {
        source = command == .window ? .window : .area
        action = command == .picker ? .area : command
        showsTools = command == .picker || command == .record
        directArea = command == .area || command == .previous || command == .freeze
        self.confirmed = confirmed
    }

    func start() async throws {
        let list = try await ScreenSource.content()
        available = list.windows.filter {
            $0.windowLayer == 0 && $0.owningApplication?.processID != getpid() &&
            $0.isOnScreen && $0.frame.width > 5 && $0.frame.height > 5
        }
        let screens = NSScreen.screens
        if directArea {
            for screen in screens {
                guard !finished else { return }
                let area = Region(screen, CGRect(origin: .zero, size: screen.frame.size))
                frozen[screen.displayID] = try await ScreenSource.image(.display(area), contentList: list)
            }
        }
        guard !finished else { return }
        for screen in screens {
            let w = SelectionWindow(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                    backing: .buffered, defer: false, screen: nil)
            w.setFrame(screen.frame, display: true)
            w.isReleasedWhenClosed = false
            w.isOpaque = false
            w.hasShadow = false
            w.hidesOnDeactivate = false
            w.animationBehavior = .none
            w.backgroundColor = .clear
            w.level = .screenSaver
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            w.acceptsMouseMovedEvents = true
            let view = SelectionView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.display = screen
            view.owner = self
            view.frozen = frozen[screen.displayID]
            if directArea {
                // A nonactivating panel can appear while another app still owns focus.
                view.addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect],
                                                   owner: view, userInfo: nil))
            }
            if showsTools { view.installBar() }
            w.contentView = view
            w.orderFrontRegardless()
            overlays.append(w)
            if screen == NSScreen.pointed {
                w.makeKey()
                view.updatePointer(w.mouseLocationOutsideOfEventStream)
                // AppKit can restore the menu cursor after our panel becomes key.
                // Refresh it once after presentation, even if the mouse hasn't moved.
                if directArea {
                    DispatchQueue.main.async { [weak view] in view?.refreshCursor() }
                }
            }
        }
        guard !overlays.isEmpty else { throw Notice("No display is available.") }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self, NSApp.modalWindow == nil else { return event }
            let view = self.overlays.first(where: { $0.isKeyWindow })?.contentView as? SelectionView
            if event.type == .flagsChanged {
                view?.modifiersChanged(event.modifierFlags)
                return event
            }
            if event.type == .keyUp {
                if event.keyCode == 49 { view?.setMoving(false); return nil }
                return event
            }
            if event.keyCode == 53 { self.end(nil); return nil }
            if event.keyCode == 49 {
                guard !event.isARepeat else { return nil }
                if view?.isDraggingArea == true { view?.setMoving(true); return nil }
                self.chooseSource(self.source == .window ? .area : .window)
                return nil
            }
            view?.handle(event)
            return nil
        }
    }

    func chooseSource(_ new: Command) {
        guard new != source else { return }
        source = new
        for panel in overlays {
            (panel.contentView as? SelectionView)?.resetSelection()
        }
    }

    func chooseAction(_ new: Command) {
        action = new
        for panel in overlays { (panel.contentView as? SelectionView)?.refreshBar() }
    }

    func hit(_ point: CGPoint, on display: NSScreen) -> (SCWindow, CGRect)? {
        let origin = CGDisplayBounds(display.displayID).origin
        let global = CGPoint(x: point.x + origin.x, y: point.y + origin.y)
        guard let window = available.first(where: { $0.frame.contains(global) }) else { return nil }
        return (window, window.frame.offsetBy(dx: -origin.x, dy: -origin.y))
    }

    func end(_ target: Target?) {
        guard !finished else { return }
        finished = true
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        if directArea && !overlays.isEmpty { NSCursor.arrow.set() }
        overlays.forEach { $0.orderOut(nil) }
        overlays.removeAll()
        if case let .display(region) = target, let img = frozen[region.display] {
            let rect = Region.pixels(for: region.rect, scale: CGFloat(img.width) / region.bounds.width)
            guard let cropped = img.cropping(to: rect) else { confirmed(nil, nil, action); return }
            confirmed(target, cropped, action)
        } else {
            let mode: Command = source == .display && action == .area ? .display : action
            confirmed(target, nil, mode)
        }
    }
}

final class SelectionView: NSView {
    weak var owner: Selection?
    var display: NSScreen!
    var frozen: CGImage? { didSet { backdrop = frozen?.displayImage } }
    private var backdrop: NSImage?
    private var drag: AreaDrag?
    var isDraggingArea: Bool { drag != nil }
    private var direct: Bool { owner?.directArea == true }
    private var pointerStyle: NSCursor {
        if !direct { return .crosshair }
        return source == .window ? AreaOverlay.camera : AreaOverlay.crosshair
    }
    private var bar: CaptureBar?
    private var adjusting = false
    private var start: CGPoint?
    private var moveOffset: CGPoint?
    private var aspect: CGFloat?
    private var cursor = CGPoint.zero
    private var highlighted: CGRect?
    private var hovered: SCWindow?
    private var source: Command { owner?.source ?? .area }
    private var valid: Bool { highlighted?.isEmpty == false }
    override var isFlipped: Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: pointerStyle) }
    override func cursorUpdate(with event: NSEvent) { pointerStyle.set() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    func refreshCursor() {
        guard let window, window.isVisible, direct, NSApp.modalWindow == nil,
              bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil)) else { return }
        pointerStyle.set()
    }

    func installBar() {
        let controls = CaptureBar(selection: self)
        addSubview(controls)
        bar = controls
        refreshBar()
    }

    func refreshBar() {
        guard let bar else { return }
        bar.update(source: source, action: owner?.action ?? .area, ready: valid && adjusting)
        let y = bounds.maxY - bar.frame.height - 64
        var position = CGRect(x: (bounds.midX - bar.frame.width/2).rounded(), y: y,
                              width: bar.frame.width, height: bar.frame.height)
        if let rect = highlighted, adjusting, source == .area, rect.intersects(position.insetBy(dx: -8, dy: -12)) {
            let above = rect.minY - position.height - 14
            if above > 100 { position.origin.y = above }
            else if rect.maxY + position.height + 20 < bounds.maxY { position.origin.y = rect.maxY + 14 }
            else if rect.midY > bounds.midY { position.origin.y = 102 }
        }
        bar.setFrameOrigin(position.origin)
        needsDisplay = true
    }

    func resetSelection() {
        adjusting = source == .display
        drag = nil
        start = nil
        moveOffset = nil
        highlighted = nil
        hovered = nil
        bar?.isHidden = false
        window?.invalidateCursorRects(for: self)
        updatePointer(window?.mouseLocationOutsideOfEventStream ?? .zero)
        refreshBar()
    }

    func updatePointer(_ p: CGPoint, flags: NSEvent.ModifierFlags = []) {
        cursor = convert(p, from: nil)
        if direct, bounds.contains(cursor) { pointerStyle.set() }
        if source == .window {
            let hit = owner?.hit(cursor, on: display)
            hovered = hit?.0
            highlighted = hit?.1
        } else if source == .display {
            highlighted = bounds
        } else if drag != nil {
            drag?.update(to: cursor, in: bounds, flags: flags)
            highlighted = drag?.rect
        } else if let offset = moveOffset, let rect = highlighted {
            highlighted = CGRect(x: min(max(0, (cursor.x - offset.x).rounded()), bounds.width - rect.width),
                                 y: min(max(0, (cursor.y - offset.y).rounded()), bounds.height - rect.height),
                                 width: rect.width, height: rect.height)
        } else if let start {
            highlighted = Region.clip(start, cursor, in: bounds, aspect: aspect)
        } else if direct {
            return
        }
        needsDisplay = true
    }

    func setMoving(_ moving: Bool) { drag?.moving = moving }

    func modifiersChanged(_ flags: NSEvent.ModifierFlags) {
        guard drag != nil, drag?.moving == false else { return }
        drag?.update(to: cursor, in: bounds, flags: flags)
        highlighted = drag?.rect
        needsDisplay = true
    }

    override func mouseMoved(with event: NSEvent) {
        if direct, window?.isKeyWindow == false { window?.makeKey() }
        if !adjusting { updatePointer(event.locationInWindow) }
    }
    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        let point = convert(event.locationInWindow, from: nil)
        start = nil
        moveOffset = nil
        if source == .area {
            if adjusting, let rect = highlighted, rect.insetBy(dx: -6, dy: -6).contains(point) {
                let x = point.x < rect.midX ? rect.minX : rect.maxX
                let y = point.y < rect.midY ? rect.minY : rect.maxY
                if abs(point.x - x) <= 7 && abs(point.y - y) <= 7 {
                    start = CGPoint(x: x == rect.minX ? rect.maxX : rect.minX,
                                    y: y == rect.minY ? rect.maxY : rect.minY)
                } else { moveOffset = CGPoint(x: point.x - rect.minX, y: point.y - rect.minY) }
            } else if direct {
                drag = AreaDrag(at: point, flags: event.modifierFlags)
            } else { start = point }
            bar?.isHidden = true
        }
        adjusting = false
        updatePointer(event.locationInWindow, flags: event.modifierFlags)
    }
    override func mouseDragged(with event: NSEvent) { updatePointer(event.locationInWindow, flags: event.modifierFlags) }
    override func rightMouseDown(with event: NSEvent) { owner?.end(nil) }
    override func mouseUp(with event: NSEvent) {
        updatePointer(event.locationInWindow, flags: event.modifierFlags)
        drag = nil
        moveOffset = nil
        start = nil
        bar?.isHidden = false
        if direct && !valid { owner?.end(nil); return }
        if bar != nil || (!direct && event.modifierFlags.contains(.shift) && source == .area) {
            adjusting = valid
            refreshBar()
            needsDisplay = true
            return
        }
        accept()
    }

    func accept() {
        if source == .window {
            guard let win = hovered, let pid = win.owningApplication?.processID else { NSSound.beep(); return }
            owner?.end(.window(win.windowID, pid, display.displayID))
        } else if let rect = highlighted, !rect.isEmpty {
            owner?.end(.display(Region(display, rect)))
        } else { NSSound.beep() }
    }

    func chooseSize() {
        guard source == .area else { return }
        let width = NSTextField(string: String(Int(valid ? highlighted!.width : min(640, bounds.width))))
        let height = NSTextField(string: String(Int(valid ? highlighted!.height : min(400, bounds.height))))
        width.setAccessibilityLabel("Width")
        height.setAccessibilityLabel("Height")
        let lock = checkbox("Lock aspect ratio while resizing", aspect != nil)
        let form = column([row([width.size(85), label("×"), height.size(85), label("points")]), lock])
        form.frame.size = form.fittingSize
        let origin = valid ? highlighted!.origin : cursor
        window?.level = .normal
        let apply = alert("Selection Size", "Use the corner handles to resize the area.", ["Apply","Cancel"], accessory: form) == 0
        window?.level = .screenSaver
        window?.makeKey()
        guard apply, width.integerValue > 0, height.integerValue > 0 else { return }
        let w = min(bounds.width, CGFloat(width.integerValue))
        let h = min(bounds.height, CGFloat(height.integerValue))
        let point = CGPoint(x: max(0, min(origin.x.rounded(), bounds.width - w)), y: max(0, min(origin.y.rounded(), bounds.height - h)))
        aspect = lock.state == .on ? w / h : nil
        adjusting = true
        highlighted = CGRect(origin: point, size: CGSize(width: w, height: h))
        refreshBar()
        needsDisplay = true
    }

    func handle(_ event: NSEvent) {
        guard drag == nil else { return }
        if event.keyCode == 36 { accept(); return }
        if event.keyCode == 45 { chooseSize(); return }
        guard source == .area, var rect = highlighted, !rect.isEmpty else { return }
        let distance: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
        switch event.keyCode {
        case 123: rect.origin.x = max(0, rect.minX - distance)
        case 124: rect.origin.x = min(bounds.maxX - rect.width, rect.minX + distance)
        case 125: rect.origin.y = min(bounds.maxY - rect.height, rect.minY + distance)
        case 126: rect.origin.y = max(0, rect.minY - distance)
        default: return
        }
        highlighted = rect
        refreshBar()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        if let backdrop {
            backdrop.draw(in: bounds, from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
        }
        if direct && !adjusting {
            guard let rect = highlighted, !rect.isEmpty else { return }
            if source == .window {
                NSColor(displayP3Red: 0.624, green: 0.802, blue: 0.981, alpha: 0.45).setFill()
                rect.fill(using: .sourceOver)
            } else {
                AreaOverlay.draw(rect, corner: drag?.corner ?? cursor, in: bounds)
            }
            return
        }
        let area = NSBezierPath(rect: bounds)
        area.windingRule = .evenOdd
        if let highlighted, !highlighted.isEmpty {
            area.appendRect(highlighted)
            NSColor.white.setStroke()
            let border = NSBezierPath(rect: highlighted.insetBy(dx: -1, dy: -1))
            border.lineWidth = 2
            border.stroke()
        }
        NSColor.black.withAlphaComponent(0.36).setFill()
        area.fill()
        if source == .area, adjusting, let rect = highlighted, !rect.isEmpty {
            NSColor.white.setFill()
            for x in [rect.minX, rect.maxX] {
                for y in [rect.minY, rect.maxY] {
                    NSBezierPath(ovalIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)).fill()
                }
            }
        }
        let prompt = owner?.action.rawValue ?? "Capture"
        let windowMode = source == .window
        var caption = windowMode ? "Click a window" : "Drag an area · Hold Shift to adjust · N for size"
        if bar != nil && !windowMode { caption = "Drag an area · N for size" }
        if let rect = highlighted, !rect.isEmpty {
            caption = hovered?.owningApplication?.applicationName ??
                "\(Int(rect.width)) × \(Int(rect.height)) pt   /   \(Int(rect.width * display.backingScaleFactor)) × \(Int(rect.height * display.backingScaleFactor)) px"
        }
        if adjusting {
            if source == .area { caption += aspect == nil ? "   Drag to move" : "   Ratio locked" }
            caption += "   Return to confirm"
        }
        let other = frozen == nil ? "   Space: \(windowMode ? "area" : "window")" : "   Frozen"
        let text = "\(prompt)    \(caption)\(other)    Esc: cancel" as NSString
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: NSColor.white]
        let sz = text.size(withAttributes: attrs)
        let pill = CGRect(x: (bounds.width - sz.width)/2 - 16, y: 54, width: sz.width + 32, height: 36)
        NSColor.black.withAlphaComponent(0.82).setFill()
        NSBezierPath(roundedRect: pill, xRadius: 18, yRadius: 18).fill()
        text.draw(at: CGPoint(x: pill.minX + 16, y: pill.minY + 10), withAttributes: attrs)
    }
}
