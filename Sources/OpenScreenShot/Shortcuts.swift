import AppKit
import Carbon.HIToolbox

struct Preferences: Codable {
    var days = 1
    var autoCopy = false
    var autoSave: URL?
    var small = false
    var shadow = false
    var shortcutStyle = 0

    static func read(at root: URL) throws -> Preferences {
        let path = root.appendingPathComponent("Preferences.json")
        guard FileManager.default.fileExists(atPath: path.path) else { return Preferences() }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: path))
    }
    func save(at root: URL) throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        try JSONEncoder().encode(self).write(to: root.appendingPathComponent("Preferences.json"), options: .atomic)
    }
}

final class Shortcuts {
    static let mappings: [(Command, Int, String)] = [
        (.area, kVK_ANSI_4, "4"), (.window, kVK_ANSI_5, "5"), (.display, kVK_ANSI_3, "3"),
        (.text, kVK_ANSI_2, "2"), (.history, kVK_ANSI_1, "1"), (.record, kVK_ANSI_6, "6"),
        (.discreet, kVK_ANSI_7, "7"), (.previous, kVK_ANSI_8, "8")
    ]
    static let styles = ["⌃ ⇧", "⌃ ⌥ ⇧", "⌃ ⌥ ⌘", "Off"]
    var command: ((Command) -> Void)?
    private var tokens: [EventHotKeyRef] = []
    private var handler: EventHandlerRef?
    private(set) var style = 3

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, user in
            guard let event, let user else { return OSStatus(eventNotHandledErr) }
            var code = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &code) == noErr,
                  code.signature == 0x46504E31, Shortcuts.mappings.indices.contains(Int(code.id))
            else { return OSStatus(eventNotHandledErr) }
            let shortcuts = Unmanaged<Shortcuts>.fromOpaque(user).takeUnretainedValue()
            let value = Shortcuts.mappings[Int(code.id)].0
            DispatchQueue.main.async { shortcuts.command?(value) }
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
    func set(_ new: Int) throws {
        guard Self.styles.indices.contains(new), new != style else { return }
        var fresh: [EventHotKeyRef] = []
        if new != 3 {
            let flags = [controlKey | shiftKey, controlKey | optionKey | shiftKey, controlKey | optionKey | cmdKey]
            for (index, mapping) in Self.mappings.enumerated() {
                var ref: EventHotKeyRef?
                let ident = EventHotKeyID(signature: 0x46504E31, id: UInt32(index))
                let status = RegisterEventHotKey(UInt32(mapping.1), UInt32(flags[new]), ident, GetApplicationEventTarget(), 0, &ref)
                guard status == noErr, let ref else {
                    for token in fresh { UnregisterEventHotKey(token) }
                    throw Notice("\(Self.styles[new]) \(mapping.2) is already in use. Choose another shortcut group in Settings.")
                }
                fresh.append(ref)
            }
        }
        for token in tokens { UnregisterEventHotKey(token) }
        tokens = fresh
        style = new
    }
    @MainActor func showShortcut(for value: Command, on item: NSMenuItem) {
        let modifiers: [NSEvent.ModifierFlags] = [
            [.control, .shift], [.control, .option, .shift], [.control, .option, .command]
        ]
        guard modifiers.indices.contains(style),
              let mapping = Self.mappings.first(where: { $0.0 == value }) else { return }
        item.keyEquivalent = mapping.2
        item.keyEquivalentModifierMask = modifiers[style]
    }
    deinit {
        for token in tokens { UnregisterEventHotKey(token) }
        if let handler { RemoveEventHandler(handler) }
    }
}
