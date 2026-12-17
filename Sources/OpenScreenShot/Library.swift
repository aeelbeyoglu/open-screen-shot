import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Notice: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

enum Raster {
    static func read(_ url: URL, maxSize: Int? = nil) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw Notice("Couldn’t read this image. Choose a PNG or JPEG file.")
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxSize ?? 32768,
            kCGImageSourceShouldCacheImmediately: true
        ]
        if maxSize == nil, let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let w = info[kCGImagePropertyPixelWidth] as? Int, let h = info[kCGImagePropertyPixelHeight] as? Int {
            try checkSize(w, h)
        }
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw Notice("This image is empty or damaged.") }
        return image
    }

    static func checkSize(_ w: Int, _ h: Int) throws {
        guard (1...32768).contains(w), (1...32768).contains(h), w*h <= 80_000_000
        else { throw Notice("Choose dimensions between 1 and 32,768 pixels, up to 80 megapixels.") }
    }

    static func bitmap(_ w: Int, _ h: Int) throws -> CGContext {
        try checkSize(w, h)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                  bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw Notice("The image is too large to render.") }
        return context
    }

    static func resize(_ image: CGImage, width: Int, height: Int, backdrop: CGColor? = nil) throws -> CGImage {
        let c = try bitmap(width, height)
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        if let backdrop { c.setFillColor(backdrop); c.fill(bounds) }
        c.interpolationQuality = .high
        c.draw(image, in: bounds)
        guard let output = c.makeImage() else { throw Notice("Image conversion failed.") }
        return output
    }

    static func encode(_ image: CGImage, jpegQuality: Double? = nil, dark: Bool = false) throws -> Data {
        let data = NSMutableData()
        let type = jpegQuality == nil ? UTType.png : .jpeg
        guard let dest = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)
        else { throw Notice("No image encoder available.") }
        if let quality = jpegQuality {
            let flat = try resize(image, width: image.width, height: image.height,
                                  backdrop: CGColor(gray: dark ? 0 : 1, alpha: 1))
            CGImageDestinationAddImage(dest, flat, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        } else {
            CGImageDestinationAddImage(dest, image, nil)
        }
        guard CGImageDestinationFinalize(dest) else { throw Notice("Couldn’t encode the image.") }
        return data as Data
    }

    static func copy(_ image: CGImage, to board: NSPasteboard = .general) throws {
        let data = try encode(image)
        let item = NSPasteboardItem()
        item.setData(data, forType: .png)
        if let tiff = NSBitmapImageRep(cgImage: image).tiffRepresentation {
            item.setData(tiff, forType: .tiff)
        }
        board.clearContents()
        guard board.writeObjects([item]) else { throw Notice("Couldn’t copy the image.") }
    }
}

extension CGImage {
    var displayImage: NSImage {
        NSImage(cgImage: self, size: NSSize(width: width, height: height))
    }
}

final class Capture {
    let id = UUID()
    let created: Date
    let movie: Bool
    let url: URL?
    let isPrivate: Bool
    private var memory: CGImage?
    var preview: NSImage?
    var delivered = false
    var title: String { movie ? "Recording" : "Screenshot" }
    var name: String { Self.filename(title, date: created) + (movie ? ".mp4" : ".png") }

    static func filename(_ title: String, date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return title + " " + f.string(from: date)
    }

    init(url: URL?, image: CGImage? = nil, created: Date = Date(), privateMode: Bool = false) {
        self.url = url
        self.created = created
        isPrivate = privateMode
        movie = url?.pathExtension == "mp4"
        memory = url == nil ? image : nil
    }

    func image() throws -> CGImage {
        if let memory { return memory }
        guard let url, !movie else { throw Notice("This image is no longer available.") }
        return try Raster.read(url)
    }

    func thumbnail() -> NSImage? {
        if let preview { return preview }
        if let memory { return memory.displayImage }
        if !movie, let url { preview = try? Raster.read(url, maxSize: 400).displayImage }
        return preview
    }

    func replace(with image: CGImage) throws {
        guard !movie else { throw Notice("Choose a still image.") }
        if let url {
            try Raster.encode(image).write(to: url, options: .atomic)
            try? FileManager.default.setAttributes([.modificationDate: created], ofItemAtPath: url.path)
        } else {
            memory = image
        }
        preview = nil
        delivered = false
    }

    func export(to destination: URL) throws {
        if movie, let url {
            if url.standardizedFileURL == destination.standardizedFileURL { throw Notice("Choose another location for the copy.") }
            let temp = destination.deletingLastPathComponent().appendingPathComponent(".\(UUID()).mp4")
            defer { try? FileManager.default.removeItem(at: temp) }
            try FileManager.default.copyItem(at: url, to: temp)
            if FileManager.default.fileExists(atPath: destination.path) {
                _ = try FileManager.default.replaceItemAt(destination, withItemAt: temp)
            } else {
                try FileManager.default.moveItem(at: temp, to: destination)
            }
        } else {
            try Raster.encode(image()).write(to: destination, options: .atomic)
        }
        delivered = true
    }
}

final class Library {
    let root: URL
    let history: URL
    let recovery: URL
    let temporary: URL
    private let files = FileManager.default
    private(set) var historyLoaded = false
    private(set) var entries: [Capture] = []
    var days: Int
    var limit: Int64 = 2_000_000_000

    static func location() -> URL {
        let dist = Bundle.main.bundleURL.deletingLastPathComponent()
        let dev = dist.deletingLastPathComponent()
        if dist.lastPathComponent == "dist", FileManager.default.fileExists(atPath: dev.appendingPathComponent("Package.swift").path) {
            return dev.appendingPathComponent(".framepin")
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Framepin", isDirectory: true)
    }

    init(root: URL, days: Int, loadHistoryOnLaunch: Bool = true) throws {
        self.root = root
        self.days = days
        history = root.appendingPathComponent("Recents", isDirectory: true)
        recovery = root.appendingPathComponent("Recovery", isDirectory: true)
        temporary = root.appendingPathComponent("Temporary", isDirectory: true)
        try cleanTemporary()
        if loadHistoryOnLaunch { try loadHistory() }
    }

    func loadHistory() throws {
        guard !historyLoaded else { return }
        guard files.fileExists(atPath: history.path) else { historyLoaded = true; return }
        var stored: [Capture] = []
        for file in try files.contentsOfDirectory(at: history, includingPropertiesForKeys: [.contentModificationDateKey]) {
            guard ["png", "mp4"].contains(file.pathExtension),
                  UUID(uuidString: file.deletingPathExtension().lastPathComponent) != nil else { continue }
            let t = try file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate ?? Date()
            stored.append(Capture(url: file, created: t))
        }
        entries = stored.sorted { $0.created > $1.created }
        historyLoaded = true
        try prune()
    }

    private func prepareHistory() throws {
        try loadHistory()
        try files.createDirectory(at: history, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    func cleanTemporary() throws {
        guard files.fileExists(atPath: temporary.path) else { return }
        try files.removeItem(at: temporary)
    }

    func add(_ image: CGImage, privateMode: Bool = false) throws -> Capture {
        if privateMode || days == 0 { return Capture(url: nil, image: image, privateMode: true) }
        try prepareHistory()
        let url = history.appendingPathComponent("\(UUID()).png")
        try Raster.encode(image).write(to: url, options: .atomic)
        let entry = Capture(url: url)
        entries.insert(entry, at: 0)
        return entry
    }

    func addMovie(_ file: URL, privateMode: Bool) throws -> Capture {
        let ephemeral = privateMode || days == 0
        if ephemeral {
            try files.createDirectory(at: temporary, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } else { try prepareHistory() }
        let url = (ephemeral ? temporary : history).appendingPathComponent("\(UUID()).mp4")
        try files.moveItem(at: file, to: url)
        let entry = Capture(url: url, privateMode: ephemeral)
        if !ephemeral { entries.insert(entry, at: 0) }
        return entry
    }

    func remove(_ item: Capture) throws {
        if let url = item.url, files.fileExists(atPath: url.path) { try files.removeItem(at: url) }
        entries.removeAll { $0 === item }
    }

    func prune(keeping: Set<UUID> = [], now: Date = Date()) throws {
        var used: Int64 = 0
        for item in entries {
            guard let file = item.url else { continue }
            let bytes = Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
            if !keeping.contains(item.id) && (days == 0 || now.timeIntervalSince(item.created) > Double(days) * 86400 ||
                (used + bytes > limit && used > 0)) {
                try remove(item)
            } else { used += bytes }
        }
    }
}
