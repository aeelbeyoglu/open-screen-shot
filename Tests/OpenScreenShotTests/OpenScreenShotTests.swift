import AppKit
import Testing
import AVFoundation
import CoreImage.CIFilterBuiltins
@testable import OpenScreenShot

private let repository = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

private func folder() throws -> URL {
    let directory = repository.appendingPathComponent(".build/tests/\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    return directory
}

private func fixture() throws -> CGImage {
    let c = try Raster.bitmap(160, 100)
    c.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    c.fill(CGRect(x: 0, y: 50, width: 160, height: 50))
    c.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    c.fill(CGRect(x: 0, y: 0, width: 160, height: 50))
    return try #require(c.makeImage())
}

private func rgba(_ image: CGImage, x: Int, y: Int) throws -> [UInt8] {
    let one = try #require(image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
    let c = try Raster.bitmap(1, 1)
    c.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    let pixels = try #require(c.data).assumingMemoryBound(to: UInt8.self)
    return (0..<4).map { pixels[$0] }
}

@Suite(.serialized)
struct OpenScreenShotTests {
    @Test func releaseIdentity() throws {
        let data = try Data(contentsOf: repository.appendingPathComponent("Resources/Info.plist"))
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        let info = try #require(plist as? [String: Any])
        #expect(OpenScreenShot.name == "Open Screen Shot")
        for key in ["CFBundleName", "CFBundleDisplayName", "CFBundleExecutable"] {
            #expect(info[key] as? String == OpenScreenShot.name)
        }
        // Existing installations and saved documents must keep working across a rename.
        #expect(info["CFBundleIdentifier"] as? String == "com.elbeyoglu.opencleanshot")
        let documents = try #require(info["CFBundleDocumentTypes"] as? [[String: Any]])
        let extensions = try #require(documents.first?["CFBundleTypeExtensions"] as? [String])
        #expect(Set(Project.readableExtensions).isSubset(of: extensions))
        let exports = try #require(info["UTExportedTypeDeclarations"] as? [[String: Any]])
        let tags = try #require(exports.first?["UTTypeTagSpecification"] as? [String: Any])
        #expect((tags["public.filename-extension"] as? [String])?.first == Project.fileExtension)
    }

    @Test func mapping() {
        let rect = Region.clip(CGPoint(x: 460, y: 340), CGPoint(x: 60, y: 40), in: CGRect(x: 0, y: 0, width: 1200, height: 800))
        #expect(Region.pixels(for: rect, scale: 2) == CGRect(x: 120, y: 80, width: 800, height: 600))
        #expect(Region.pixels(for: rect, scale: 1) == rect)
        #expect(Region.clip(.zero, .zero, in: rect).isEmpty)
        let bounded = Region.clip(CGPoint(x: 30, y: 35), CGPoint(x: 90, y: 160), in: CGRect(x: 0, y: 0, width: 100, height: 90))
        #expect(bounded == CGRect(x: 30, y: 35, width: 60, height: 55))
        #expect(ScreenSource.videoSize(CGSize(width: 3840, height: 2160)) == CGSize(width: 1920, height: 1080))
        #expect(ScreenSource.videoSize(CGSize(width: 301, height: 251)) == CGSize(width: 302, height: 252))
    }

    @Test @MainActor func stepNumbersContrastWithTheirFill() throws {
        let image = try fixture()
        var state = Drawing(image: image)
        for color in [[CGFloat(1), 1, 1], [1, 0.77, 0.04], [0, 0, 0]] {
            state.marks = [Mark(tool: .step, points: [CGPoint(x: 80, y: 50)], color: color, width: 8, text: "1")]
            let rendered = try state.render(image)
            let digit = try (74...86).map { try rgba(rendered, x: $0, y: 50)[0] }
            if color[0] == 1 { #expect(digit.min() == 0) }
            else { #expect(digit.max() == 255) }
        }
    }

    @Test @MainActor func coversAndCrops() throws {
        let image = try fixture()
        var s = Drawing(image: image)
        let raw = try s.render(image)
        #expect(try rgba(raw, x: 5, y: 5) == [255, 0, 0, 255])
        #expect(try rgba(raw, x: 5, y: 85) == [0, 0, 255, 255])
        s.crop = CGRect(x: 10, y: 10, width: 120, height: 80)
        s.marks = [Mark(tool: .cover, points: [.init(x: 30, y: 15), .init(x: 90, y: 45)], color: [0,0,0], width: 4)]
        s.output = CGSize(width: 60, height: 40)
        let result = try s.render(image)
        #expect(result.width == 60 && result.height == 40)
        #expect(try rgba(result, x: 20, y: 9) == [0, 0, 0, 255])
        #expect(try rgba(result, x: 20, y: 34) == [0, 0, 255, 255])
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        try Raster.copy(result, to: pasteboard)
        #expect(pasteboard.string(forType: .string) == nil)
        #expect(pasteboard.string(forType: .fileURL) == nil)
        for type in [NSPasteboard.PasteboardType.png, .tiff] {
            let data = try #require(pasteboard.data(forType: type))
            let decoded = try #require(NSBitmapImageRep(data: data)?.cgImage)
            #expect(decoded.width == 60)
            #expect(try rgba(decoded, x: 20, y: 9) == [0, 0, 0, 255])
        }
    }

    @Test @MainActor func editableProject() throws {
        let image = try fixture()
        let view = Canvas(source: image, drawing: Drawing(image: image))
        var s = view.drawing
        for tool in Tool.allCases where ![.move,.crop,.image].contains(tool) {
            s.marks.append(Mark(tool: tool, points: [.init(x: 15, y: 20), .init(x: 120, y: 56)], color: [0.2,0.4,0.9], width: 3, text: "A"))
        }
        view.commit(s)
        view.undoEdit()
        #expect(view.drawing.marks.isEmpty)
        view.redoEdit()
        #expect(view.drawing == s)
        let (base, loaded) = try Project.load(Project.save(image, s))
        #expect(loaded == s && base.width == image.width)
        #expect(try loaded.render(base).width == image.width)
        let newer = Project(version: 99, base: Data(), drawing: s)
        #expect(throws: Notice.self) { try Project.load(PropertyListEncoder().encode(newer)) }
        #expect(throws: Notice.self) { try Raster.checkSize(1_000_000, 1_000_000) }
    }

    @Test @MainActor func renamedProjectCompatibility() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let image = try fixture()
        let drawing = Drawing(image: image)
        let data = try Project.save(image, drawing)
        #expect(Project.fileExtension == "openscreenshot")
        for ext in ["openscreenshot", "OpenScreenShot", "opencleanshot", "framepin"] {
            let url = root.appendingPathComponent("Markup").appendingPathExtension(ext)
            try data.write(to: url)
            let (restored, state) = try #require(try Project.openIfProject(url))
            #expect(restored.width == image.width && state == drawing)
        }
        #expect(try Project.openIfProject(root.appendingPathComponent("Screenshot.png")) == nil)
    }

    @Test @MainActor func historyAndPrivacy() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let lib = try Library(root: dir, days: 1)
        let image = try fixture()
        let hidden = try lib.add(image, privateMode: true)
        #expect(hidden.url == nil && lib.entries.isEmpty)
        let entry = try lib.add(image)
        let out = dir.appendingPathComponent("original.png")
        try entry.export(to: out)
        _ = entry.thumbnail()
        try entry.replace(with: Raster.resize(image, width: 80, height: 50))
        #expect(entry.preview == nil)
        let restored = try Library(root: dir, days: 1)
        #expect(restored.entries.count == 1)
        let rec = try #require(restored.entries.first)
        #expect(try rec.image().width == 80)
        let tomorrow = Date().addingTimeInterval(90000)
        try restored.prune(keeping: [rec.id], now: tomorrow)
        #expect(restored.entries.count == 1)
        try restored.prune(now: tomorrow)
        #expect(restored.entries.isEmpty)
        #expect(try Raster.read(out).width == 160)
        restored.days = 0
        #expect(try restored.add(image).url == nil)
    }

    @Test func fileCollisions() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        try App.writeUnique(Data([1]), to: dir, name: "Test")
        try App.writeUnique(Data([2]), to: dir, name: "Test")
        #expect(try Data(contentsOf: dir.appendingPathComponent("Test.png")) == Data([1]))
        #expect(try Data(contentsOf: dir.appendingPathComponent("Test (2).png")) == Data([2]))
    }

    @Test @MainActor func textAndQR() throws {
        let context = try Raster.bitmap(1000, 260)
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 1000, height: 260))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        ("HELLO SCREEN" as NSString).draw(at: NSPoint(x: 48,y: 80), withAttributes: [.font: NSFont.systemFont(ofSize: 70), .foregroundColor: NSColor.black])
        NSGraphicsContext.restoreGraphicsState()
        let text = try Recognition.read(#require(context.makeImage()), language: "en-US")
        #expect(text.uppercased().contains("HELLO"))
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data("OPEN-SCREEN-SHOT-42".utf8)
        let qr = try #require(filter.outputImage?.transformed(by: .init(scaleX: 12,y: 12)))
        let padded = qr.composited(over: CIImage(color: .white).cropped(to: qr.extent.insetBy(dx: -64, dy: -64)))
        let code = try #require(CIContext().createCGImage(padded, from: padded.extent))
        #expect(try Recognition.read(code).contains("OPEN-SCREEN-SHOT-42"))
    }
}

extension OpenScreenShotTests {
    @Test @MainActor func nativeWindows() throws {
        _ = NSApplication.shared
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let library = try Library(root: dir, days: 1)
        let home = Home(library: library, run: { _ in }, handle: { _,_ in })
        func snapshot(_ window: NSWindow, _ name: String) throws {
            let content = try #require(window.contentView)
            content.layoutSubtreeIfNeeded()
            let bitmap = try #require(content.bitmapImageRepForCachingDisplay(in: content.bounds))
            content.cacheDisplay(in: content.bounds, to: bitmap)
            let rendered = try #require(bitmap.cgImage)
            let background = content.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? 0.16 : 0.96
            let composite = try Raster.resize(rendered, width: Int(content.bounds.width), height: Int(content.bounds.height),
                                              backdrop: CGColor(gray: background, alpha: 1))
            let data = try Raster.encode(composite)
            #expect(data.count > 500)
            let folder = dir.deletingLastPathComponent()
            try data.write(to: folder.appendingPathComponent("\(name).png"), options: .atomic)
        }
        try snapshot(home.panel, "home")
        let shot = try library.add(fixture())
        home.refresh()
        try snapshot(home.panel, "recents")
        let editor = Editor(image: try shot.image(), capture: shot)
        try snapshot(editor.panel, "editor")
        #expect(editor.canvas.frame.size.width > 10)
        let preview = PreviewCard(shot, screen: .main, handle: { _,_ in })
        try snapshot(preview.panel, "card")
        preview.close()
    }

    private func video(at url: URL, frames: Int) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 320, AVVideoHeightKey: 180
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: 320, kCVPixelBufferHeightKey as String: 180
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? Notice("Writer failed to start") }
        writer.startSession(atSourceTime: .zero)
        let pool = try #require(adaptor.pixelBufferPool)
        for index in 0..<frames {
            var waits = 0
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(for: .milliseconds(10))
                waits += 1
                guard waits < 500 else { throw Notice("Timed out waiting for the movie writer.") }
            }
            var buffer: CVPixelBuffer?
            guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let buffer else { throw Notice("Missing buffer.") }
            CVPixelBufferLockBaseAddress(buffer, [])
            memset(CVPixelBufferGetBaseAddress(buffer), Int32(50 + index), CVPixelBufferGetBytesPerRow(buffer) * 180)
            CVPixelBufferUnlockBaseAddress(buffer, [])
            guard adaptor.append(buffer, withPresentationTime: CMTime(value: Int64(index), timescale: 30)) else { throw Notice("No frame written.") }
        }
        writer.endSession(atSourceTime: CMTime(value: Int64(frames), timescale: 30))
        input.markAsFinished()
        await writer.finishWriting()
        if let error = writer.error { throw error }
    }

    @Test func recordingPipeline() async throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let library = try Library(root: dir, days: 1)
        let take = library.recovery.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: take, withIntermediateDirectories: true)
        try await video(at: take.appendingPathComponent("part-000001.mp4"), frames: 30)
        try await video(at: take.appendingPathComponent("part-000002.mp4"), frames: 45)
        let parts = try Movies.segments(take)
        #expect(parts.count == 2)
        let output = try await Movies.combine(parts, in: take)
        let recording = try library.addMovie(output, privateMode: false)
        let file = try #require(recording.url)
        let duration = try await AVURLAsset(url: file).load(.duration).seconds
        #expect(abs(duration - 2.5) < 0.05)
        let trimmed = dir.appendingPathComponent("trim.mp4")
        try await Movies.trim(file, from: 0.5, to: 1.75, destination: trimmed)
        let asset = AVURLAsset(url: trimmed)
        let length = try await asset.load(.duration).seconds
        #expect(abs(length - 1.25) < 0.05)
        #expect(try await asset.load(.isPlayable))
        #expect(try await asset.loadTracks(withMediaType: .video).count == 1)
        let ephemeral = try library.addMovie(trimmed, privateMode: true)
        #expect(library.entries.count == 1 && ephemeral.isPrivate)
        try library.cleanTemporary()
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(!FileManager.default.fileExists(atPath: try #require(ephemeral.url).path))
    }
}

extension OpenScreenShotTests {
    @Test @MainActor func nativeEditorGestures() throws {
        _ = NSApplication.shared
        let image = try fixture()
        let editor = Editor(image: image)
        let canvas = editor.canvas
        let host = editor.panel
        host.contentView?.layoutSubtreeIfNeeded()
        func mouse(_ kind: NSEvent.EventType, _ p: CGPoint) throws -> NSEvent {
            let pixel = CGPoint(x: p.x * canvas.zoom, y: p.y * canvas.zoom)
            return try #require(NSEvent.mouseEvent(with: kind, location: canvas.convert(pixel, to: nil),
                modifierFlags: [], timestamp: 0, windowNumber: host.windowNumber, context: nil,
                eventNumber: 1, clickCount: 1, pressure: 1))
        }
        canvas.tool = .cover
        canvas.mouseDown(with: try mouse(.leftMouseDown, CGPoint(x: 16, y: 12)))
        canvas.mouseDragged(with: try mouse(.leftMouseDragged, CGPoint(x: 85, y: 50)))
        canvas.mouseUp(with: try mouse(.leftMouseUp, CGPoint(x: 85, y: 50)))
        #expect(canvas.drawing.hasCover)
        #expect(try rgba(canvas.drawing.render(image), x: 40, y: 20) == [0,0,0,255])
        canvas.tool = .move
        canvas.mouseDown(with: try mouse(.leftMouseDown, CGPoint(x: 40, y: 20)))
        canvas.mouseDragged(with: try mouse(.leftMouseDragged, CGPoint(x: 80, y: 20)))
        canvas.mouseUp(with: try mouse(.leftMouseUp, CGPoint(x: 80, y: 20)))
        let moved = try canvas.drawing.render(image)
        #expect(try rgba(moved, x: 40, y: 20) == [255,0,0,255])
        #expect(try rgba(moved, x: 100, y: 20) == [0,0,0,255])
        canvas.editSelected("Duplicate")
        #expect(canvas.drawing.marks.count == 2)
        canvas.editSelected("Delete")
        #expect(canvas.drawing.marks.count == 1)
    }

    @Test @MainActor func libraryPressureAndDefaults() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        var prefs = try Preferences.read(at: root)
        #expect(!prefs.autoCopy && prefs.autoSave == nil && prefs.days == 1)
        prefs.days = 7
        try prefs.save(at: root)
        #expect(try Preferences.read(at: root).days == 7)
        let library = try Library(root: root, days: 7)
        let first = try library.add(fixture())
        let second = try library.add(fixture())
        library.limit = 1
        try library.prune()
        #expect(library.entries.count == 1)
        #expect(library.entries.first === second)
        #expect(!FileManager.default.fileExists(atPath: try #require(first.url).path))
        let pin = PinPanel(contentRect: NSRect(x: 0, y: 0, width: 120, height: 100), styleMask: [.borderless], backing: .buffered, defer: false)
        pin.locked = true
        #expect(pin.ignoresMouseEvents && !pin.canBecomeKey)
        pin.locked = false
        #expect(!pin.ignoresMouseEvents && pin.canBecomeKey)
    }
}

extension OpenScreenShotTests {
    @Test func preservesSoundAcrossPause() async throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let silent = dir.appendingPathComponent("video.mp4")
        let tone = dir.appendingPathComponent("tone.caf")
        let segment = dir.appendingPathComponent("part-000001.mp4")
        try await video(at: silent, frames: 30)
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 48000))
        buffer.frameLength = 48000
        let samples = try #require(buffer.floatChannelData?[0])
        for i in 0..<48000 { samples[i] = Float(sin(Double(i) * 2 * .pi * 440 / 48000)) * 0.1 }
        do {
            let file = try AVAudioFile(forWriting: tone, settings: format.settings)
            try file.write(from: buffer)
        }
        let movie = AVMutableComposition()
        let interval = CMTimeRange(start: .zero, duration: CMTime(value: 1, timescale: 1))
        for (url, type) in [(silent, AVMediaType.video), (tone, AVMediaType.audio)] {
            let asset = AVURLAsset(url: url)
            let tracks = try await asset.loadTracks(withMediaType: type)
            let track = try #require(tracks.first)
            let channel = try #require(movie.addMutableTrack(withMediaType: type, preferredTrackID: kCMPersistentTrackID_Invalid))
            try channel.insertTimeRange(interval, of: track, at: .zero)
        }
        let encoder = try #require(AVAssetExportSession(asset: movie, presetName: AVAssetExportPresetHighestQuality))
        try await encoder.export(to: segment, as: .mp4)
        let combined = try await Movies.combine([segment, segment], in: dir)
        let asset = AVURLAsset(url: combined)
        let sounds = try await asset.loadTracks(withMediaType: .audio)
        let sound = try #require(sounds.first)
        let length = try await sound.load(.timeRange).duration.seconds
        let duration = try await asset.load(.duration).seconds
        #expect(abs(duration - 2) < 0.05)
        #expect(abs(duration - length) < 0.08)
    }
}

extension OpenScreenShotTests {
    @Test func deferredDevelopmentHistory() throws {
        let dir = try folder()
        defer { try? FileManager.default.removeItem(at: dir) }
        let root = dir.appendingPathComponent(".framepin")
        let fresh = try Library(root: root, days: 1, loadHistoryOnLaunch: false)
        #expect(!fresh.historyLoaded)
        let image = try fixture()
        _ = try fresh.add(image, privateMode: true)
        #expect(!fresh.historyLoaded)
        try fresh.loadHistory()
        #expect(fresh.entries.isEmpty && !FileManager.default.fileExists(atPath: root.path))
        _ = try fresh.add(image)
        let relaunch = try Library(root: root, days: 1, loadHistoryOnLaunch: false)
        #expect(!relaunch.historyLoaded)
        _ = try relaunch.add(image)
        try relaunch.loadHistory()
        #expect(relaunch.entries.count == 2)
    }

    @Test @MainActor func menuMarkAppearance() throws {
        for dark in [false, true] {
            for highContrast in [false, true] {
                let context = try Raster.bitmap(32, 32)
                context.scaleBy(x: 2, y: 2)
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
                CaptureMark.draw(in: CGRect(x: 0, y: 0, width: 16, height: 16), dark: dark, highContrast: highContrast)
                NSGraphicsContext.restoreGraphicsState()

                let image = try #require(context.makeImage())
                let left = try rgba(image, x: 3, y: 15)
                let right = try rgba(image, x: 28, y: 15)
                #expect(try rgba(image, x: 16, y: 16)[3] == 0)
                #expect(left[3] == 255 && right[3] == 255)
                if highContrast {
                    let solid: [UInt8] = dark ? [255, 255, 255, 255] : [0, 0, 0, 255]
                    #expect(left == solid && right == solid)
                } else {
                    #expect(left[2] > left[0] && right[0] > right[1])
                }
            }
        }
    }

    @Test @MainActor func menuBarCommands() throws {
        _ = NSApplication.shared
        let menu = NSMenu()
        let keys = Shortcuts()
        var called: [(Command, Int)] = []
        func populate(taking: Bool = false) {
            menu.removeAllItems()
            StatusMenu.populate(menu, keys: keys, recorder: nil, taking: taking,
                                run: { command, _, delay in called.append((command, delay)) },
                                cancel: { called.removeAll() })
            menu.update()
        }
        populate()
        #expect(!StatusMenu.mark.isTemplate)
        #expect(StatusMenu.mark.accessibilityDescription == "Open Screen Shot")
        #expect(StatusMenu.mark.size == NSSize(width: 16, height: 16))
        #expect(menu.items.prefix(7).map(\.title) == ["All-In-One", "Capture Area", "Capture Fullscreen",
                "Capture Window", "Self-Timer", "Capture Text (OCR)", "Record Screen"])
        #expect(menu.items.prefix(7).allSatisfy { $0.image?.isTemplate == true })
        #expect(menu.items.allSatisfy { $0.keyEquivalent.isEmpty })
        menu.performActionForItem(at: 0)
        #expect(called.first?.0 == .picker)
        let timer = try #require(menu.item(withTitle: "Self-Timer")?.submenu)
        for i in 0..<timer.numberOfItems { timer.performActionForItem(at: i) }
        #expect(called.map(\.1) == [0, 3, 5, 10])
        #expect(called.dropFirst().allSatisfy { $0.0 == .display })
        populate(taking: true)
        #expect(menu.items.map(\.title) == ["Cancel Capture"])
        menu.performActionForItem(at: 0)
        #expect(called.isEmpty)
    }

    @Test @MainActor func pickerAndDirectSelection() throws {
        _ = NSApplication.shared
        let display = try #require(NSScreen.main)
        let host = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1024, height: 680), styleMask: [.borderless],
                            backing: .buffered, defer: false)
        let view = SelectionView(frame: host.contentView!.bounds)
        view.display = display
        host.contentView = view
        var selections: [(Target?, Command)] = []
        func drag(_ a: CGPoint, _ b: CGPoint) throws {
            func mouse(_ kind: NSEvent.EventType, _ p: CGPoint) throws -> NSEvent {
                try #require(NSEvent.mouseEvent(with: kind, location: view.convert(p, to: nil),
                    modifierFlags: [], timestamp: 0, windowNumber: host.windowNumber, context: nil,
                    eventNumber: 1, clickCount: 1, pressure: 1))
            }
            view.mouseDown(with: try mouse(.leftMouseDown, a))
            view.mouseDragged(with: try mouse(.leftMouseDragged, b))
            view.mouseUp(with: try mouse(.leftMouseUp, b))
        }
        let direct = Selection(command: .area) { target, _, mode in selections.append((target, mode)) }
        view.owner = direct
        try drag(CGPoint(x: 50, y: 40), CGPoint(x: 450, y: 340))
        #expect(selections.count == 1)
        #expect(selections.first?.1 == .area)
        let picker = Selection(command: .picker) { target, _, mode in selections.append((target, mode)) }
        view.owner = picker
        view.installBar()
        view.resetSelection()
        try drag(.zero, .zero)
        try drag(CGPoint(x: 50, y: 40), CGPoint(x: 450, y: 340))
        try drag(CGPoint(x: 120, y: 120), CGPoint(x: 190, y: 180))
        try drag(CGPoint(x: 520, y: 400), CGPoint(x: 570, y: 420))
        #expect(selections.count == 1)
        let bar = try #require(view.subviews.first as? CaptureBar)
        #expect(bar.frame.width > 380 && bar.frame.height >= 44 && view.bounds.contains(bar.frame))
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        view.layoutSubtreeIfNeeded()
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let rendered = try Raster.resize(#require(bitmap.cgImage), width: 1024, height: 680, backdrop: CGColor(gray: 0.63, alpha: 1))
        try Raster.encode(rendered).write(to: root.deletingLastPathComponent().appendingPathComponent("picker.png"))
        picker.chooseAction(.text)
        view.accept()
        #expect(selections.count == 2)
        #expect(selections.last?.1 == .text)
        guard case .display(let area) = selections.last?.0 else { Issue.record("Missing selection"); return }
        #expect(area.rect == CGRect(x: 120, y: 100, width: 450, height: 320))
        #expect(Region.clip(CGPoint(x: 500, y: 440), .zero, in: view.bounds, aspect: 4.0/3.0) ==
                CGRect(x: 0, y: 65, width: 500, height: 375))
        let cancel = Selection(command: .record) { target, _, mode in selections.append((target, mode)) }
        #expect(cancel.showsTools && cancel.action == .record)
        cancel.end(nil)
        cancel.end(.display(area))
        #expect(selections.count == 3)
        #expect(selections.last?.0 == nil)
    }

    @Test func areaModifiersAndReverseDrag() {
        let bounds = CGRect(x: 0, y: 0, width: 1728, height: 1117)
        var drag = AreaDrag(at: CGPoint(x: 648, y: 349))
        drag.update(to: CGPoint(x: 1018, y: 587), in: bounds, flags: [])
        #expect(drag.rect == CGRect(x: 648, y: 349, width: 370, height: 238))
        drag.moving = true
        drag.update(to: CGPoint(x: 1046, y: 610), in: bounds, flags: [])
        #expect(drag.rect == CGRect(x: 676, y: 372, width: 370, height: 238))
        drag.moving = false
        drag.update(to: CGPoint(x: 1078, y: 644), in: bounds, flags: [])
        drag.update(to: CGPoint(x: 1100, y: 666), in: bounds, flags: .shift)
        #expect(drag.rect.size == CGSize(width: 402, height: 294))
        drag.update(to: CGPoint(x: 1150, y: 670), in: bounds, flags: .shift)
        #expect(drag.rect.width == 402)
        drag.update(to: CGPoint(x: 1128, y: 678), in: bounds, flags: .option)
        #expect(drag.rect == CGRect(x: 224, y: 66, width: 904, height: 612))
        drag.update(to: CGPoint(x: 418, y: 172), in: bounds, flags: [])
        #expect(drag.rect == CGRect(x: 418, y: 172, width: 258, height: 200))
        drag.moving = true
        drag.update(to: CGPoint(x: -80, y: -90), in: bounds, flags: [])
        #expect(drag.rect == CGRect(x: 0, y: 0, width: 258, height: 200))
        drag.update(to: CGPoint(x: 2200, y: 1600), in: bounds, flags: [])
        #expect(drag.rect == CGRect(x: 1470, y: 917, width: 258, height: 200))
    }

    @Test @MainActor func areaBadgeAndMenu() {
        let bounds = CGRect(x: 0, y: 0, width: 1024, height: 680)
        let anchor = CGPoint(x: 512, y: 340)
        for corner in [CGPoint.zero, CGPoint(x: 0, y: 680), CGPoint(x: 1024, y: 0), CGPoint(x: 1024, y: 680)] {
            let rect = Region.clip(anchor, corner, in: bounds)
            let badge = AreaOverlay.badge(for: rect, at: corner, width: 69, in: bounds)
            #expect(bounds.contains(badge) && !badge.contains(corner))
        }
        let menu = NSMenu()
        StatusMenu.populate(menu, keys: Shortcuts(), recorder: nil, taking: false, hasPrevious: true,
                            run: { _, _, _ in }, cancel: {})
        #expect(menu.items[2].title == Command.previous.menuTitle)
        #expect(menu.items.flatMap { $0.submenu?.items ?? [] }.allSatisfy { $0.title != Command.previous.menuTitle })
    }

    @Test func shortcutReleaseDuringDrag() {
        let bounds = CGRect(x: 0, y: 0, width: 900, height: 700)
        let flags: NSEvent.ModifierFlags = [.control, .shift, .option]
        var drag = AreaDrag(at: CGPoint(x: 300, y: 280), flags: flags)
        drag.update(to: CGPoint(x: 310, y: 290), in: bounds, flags: flags)
        drag.update(to: CGPoint(x: 500, y: 400), in: bounds, flags: [.shift, .option])
        #expect(drag.rect == CGRect(x: 300, y: 280, width: 200, height: 120))
        drag.update(to: CGPoint(x: 500, y: 400), in: bounds, flags: [])
        drag.update(to: CGPoint(x: 500, y: 400), in: bounds, flags: .option)
        #expect(drag.rect == CGRect(x: 100, y: 160, width: 400, height: 240))
    }

    @Test @MainActor func areaEmptyClickAndModifiedRelease() throws {
        let display = try #require(NSScreen.main)
        let window = SelectionWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 500),
                                     styleMask: .borderless, backing: .buffered, defer: false)
        let view = SelectionView(frame: window.contentView!.bounds)
        window.contentView = view
        view.display = display
        func mouse(_ type: NSEvent.EventType, _ x: Int, _ y: Int, _ flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(with: type, location: view.convert(CGPoint(x: x, y: y), to: nil),
                modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 1, clickCount: 1, pressure: 1))
        }
        var results = [Target?]()
        let empty = Selection(command: .area) { target, _, _ in results.append(target) }
        view.owner = empty
        view.mouseDown(with: try mouse(.leftMouseDown, 24, 35))
        view.mouseUp(with: try mouse(.leftMouseUp, 24, 35))
        #expect(results.count == 1 && results[0] == nil)
        let direct = Selection(command: .area) { target, _, _ in results.append(target) }
        view.owner = direct
        view.mouseDown(with: try mouse(.leftMouseDown, 50, 40))
        view.mouseDragged(with: try mouse(.leftMouseDragged, 350, 240))
        view.mouseDragged(with: try mouse(.leftMouseDragged, 400, 245, .shift))
        view.mouseUp(with: try mouse(.leftMouseUp, 400, 245, .shift))
        direct.end(nil)
        #expect(results.count == 2)
        guard case .display(let area) = results.last ?? nil else { Issue.record("Missing area"); return }
        #expect(area.rect == CGRect(x: 50, y: 40, width: 350, height: 200))
    }

    @Test @MainActor func previewDeliveryAndHistory() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let app = try App(root: root)
        defer { NSStatusBar.system.removeStatusItem(app.status) }
        app.preferences.autoSave = root
        let item = try app.library.add(fixture())
        app.preview(item, screen: .main)
        let card = try #require(app.cards.first)
        #expect(card.panel.frame.size == CGSize(width: 210, height: 150))
        let buttons = try #require(card.panel.contentView).subviews.compactMap { $0 as? NSButton }
        #expect(buttons.count == 6 && buttons.allSatisfy(\.isHidden))
        app.act(on: item, .save, fromPreview: true)
        #expect(app.cards.isEmpty && item.delivered && app.lastDismissed === item)
        #expect(!card.panel.isVisible)
        let saved = try Raster.read(root.appendingPathComponent(item.name))
        #expect(saved.width == 160 && saved.height == 100)
        app.run(.restore)
        #expect(app.cards.first?.item === item)
        app.act(on: item, .pin, fromPreview: true)
        let pin = try #require(app.pins.first)
        #expect(app.cards.isEmpty && pin.item === item)
        pin.panel.locked = true
        #expect(pin.panel.ignoresMouseEvents)
        pin.panel.locked = false
        #expect(!pin.panel.ignoresMouseEvents)
        pin.panel.close()
        #expect(app.pins.isEmpty)
        try app.library.remove(item)
        app.prune()
        #expect(app.library.entries.isEmpty && app.lastDismissed == nil)
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(item.name).path))
    }

    @Test @MainActor func previewBurstAndRetention() throws {
        let screen = try #require(NSScreen.main)
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let app = try App(root: root)
        defer {
            app.cards.forEach { $0.close() }
            NSStatusBar.system.removeStatusItem(app.status)
        }
        let image = try fixture()
        let privateItem = try app.library.add(image, privateMode: true)
        app.preview(privateItem, screen: screen)
        let count = max(10, Int(screen.frame.height / PreviewCard.size.height) + 1)
        for _ in 0..<count { app.preview(try app.library.add(image), screen: screen) }
        #expect(app.cards.first?.item === app.library.entries.first)
        #expect(app.cards.last?.item === privateItem)
        #expect(app.cards.last?.panel.isVisible == false)
        #expect(app.cards.count + app.overflow.count == count + 1)
        #expect(!app.overflow.isEmpty && app.overflow[privateItem.id] == nil)
        #expect(app.library.entries.count == count)
        app.library.limit = 1
        app.prune()
        #expect(app.overflow.isEmpty)
        #expect(app.library.entries.map(\.id) == app.cards.filter { !$0.item.isPrivate }.map { $0.item.id })
        app.preview(privateItem, screen: screen)
        #expect(app.cards.first?.item === privateItem && app.cards.first?.panel.isVisible == true)
    }

    @Test @MainActor func promisedFileAfterDismissal() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        let item = Capture(url: nil, image: try fixture(), privateMode: true)
        let promise = autoreleasepool { CapturePromise(item).provider() }
        let writer = try #require(promise.delegate as? CapturePromise)
        let name = writer.filePromiseProvider(promise, fileNameForType: promise.fileType)
        #expect(name == item.name)
        let destination = root.appendingPathComponent(name)
        var success = false
        writer.filePromiseProvider(promise, writePromiseTo: destination) { error in success = error == nil }
        #expect(success && item.delivered)
        let exported = try Raster.read(destination)
        #expect(try rgba(exported, x: 5, y: 5) == [255, 0, 0, 255])
    }
}

extension OpenScreenShotTests {
    @Test @MainActor func filtersUseCompositedPixels() throws {
        let source = try fixture()
        let patch = try Raster.bitmap(60, 40)
        patch.setFillColor(CGColor(gray: 1, alpha: 1))
        patch.fill(CGRect(x: 0, y: 0, width: 60, height: 40))
        patch.setFillColor(CGColor(gray: 0, alpha: 1))
        patch.fill(CGRect(x: 0, y: 0, width: 30, height: 40))
        let photo = try EmbeddedImage(#require(patch.makeImage()))
        var state = Drawing(image: source)
        state.crop = CGRect(x: 10, y: 10, width: 140, height: 80)
        state.output = state.crop.size
        let corners = [CGPoint(x: 20, y: 20), CGPoint(x: 80, y: 60)]
        let layer = Mark(tool: .image, points: corners, color: [0, 0, 0], width: 1, photo: photo)
        for kind in [Tool.pixelate, .blur] {
            let effect = Mark(tool: kind, points: corners, color: [0, 0, 0], width: 16)
            state.marks = [layer, effect]
            let flat = try state.render(source)
            let left = try rgba(flat, x: 39, y: 25)
            let right = try rgba(flat, x: 40, y: 25)
            #expect(left[0] == left[1] && left[1] == left[2])
            #expect(right[0] == right[1] && right[1] == right[2])
            #expect(left[0] > 0 || right[0] < 255)
            #expect(try rgba(flat, x: 8, y: 25) == [255, 0, 0, 255])
            #expect(try rgba(flat, x: 25, y: 65) == [0, 0, 255, 255])
            let (reopened, restored) = try Project.load(Project.save(source, state))
            #expect(restored == state)
            #expect(try rgba(restored.render(reopened), x: 40, y: 25) == right)
        }
    }

    @Test @MainActor func layeredExportAndBackdropRespectCovers() throws {
        let source = try fixture()
        let canvas = Canvas(source: source, drawing: Drawing(image: source))
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        try Raster.copy(source, to: board)
        #expect(canvas.pasteImage(from: board))
        #expect(canvas.selectedMark?.tool == .image)
        canvas.undoEdit()
        #expect(canvas.drawing.marks.isEmpty)
        canvas.redoEdit()
        var state = canvas.drawing
        state.marks.append(Mark(tool: .cover, points: [.zero, CGPoint(x: 160, y: 100)], color: [1, 1, 1], width: 1))
        var bg = Backdrop()
        bg.fill = .blurred
        bg.padding = 20
        bg.radius = 0
        bg.shadow = 0
        state.background = bg
        state.output = state.bounds.size
        let editor = Editor(image: source, state: state)
        let view = try #require(editor.panel.contentView)
        func grip(_ view: NSView) -> ExportGrip? {
            if let match = view as? ExportGrip { return match }
            return view.subviews.compactMap(grip).first
        }
        let flat = try #require(try grip(view)?.render?())
        #expect(flat.width == 200 && flat.height == 140)
        let promise = FlattenedImagePromise.make(flat)
        #expect(promise.writableTypes(for: board).contains(.png))
        let png = try #require(promise.pasteboardPropertyList(forType: .png) as? Data)
        let decoded = try #require(NSBitmapImageRep(data: png)?.cgImage)
        #expect(try rgba(decoded, x: 100, y: 70) == [0, 0, 0, 255])
        for x in [1, 19, 50, 180] {
            #expect(try rgba(flat, x: x, y: 52) == [0, 0, 0, 255])
        }
        bg.fill = .solid
        bg.colors[0] = [0, 1, 0]
        bg.ratio = 1
        bg.alignment = 8
        state.background = bg
        state.output = state.bounds.size
        #expect(state.output == CGSize(width: 200, height: 200))
        let decorated = try state.render(source)
        #expect(try rgba(decorated, x: 50, y: 50) == [0, 255, 0, 255])
        #expect(try rgba(decorated, x: 50, y: 100) == [0, 0, 0, 255])
        bg.fill = .clear
        state.background = bg
        #expect(try rgba(state.render(source), x: 5, y: 10)[3] == 0)
        bg.padding = 50000
        state.background = bg
        #expect(throws: Notice.self) { try state.validate(source) }
    }

    @Test @MainActor func spotlightAndDrawingStyles() throws {
        let image = try fixture()
        var state = Drawing(image: image)
        let points = [CGPoint(x: 20, y: 20), CGPoint(x: 80, y: 60)]
        let first = Mark(tool: .spotlight, points: points, color: [0, 0, 0], width: 1)
        var second = first
        second.translate(dx: 30, dy: 0)
        second.appearance.ellipse = true
        state.marks = [first, second]
        let flat = try state.render(image)
        #expect(try rgba(flat, x: 15, y: 40)[0] < 200)
        for x in [35, 60, 90] { #expect(try rgba(flat, x: x, y: 40) == [255, 0, 0, 255]) }
        let filled = Mark(tool: .filled, points: points, color: [0, 1, 0], width: 2)
        state.marks = [filled]
        #expect(try rgba(state.render(image), x: 42, y: 32) == [0, 255, 0, 255])
        var arrow = Mark(tool: .arrow, points: points, color: [0, 1, 0], width: 4)
        var outputs = Set<Data>()
        for style in ArrowStyle.allCases {
            arrow.appearance.arrow = style
            state.marks = [arrow]
            outputs.insert(try Raster.encode(state.render(image)))
        }
        #expect(outputs.count == ArrowStyle.allCases.count)
        let legacy = Project(version: 1, base: try Raster.encode(image), drawing: Drawing(image: image))
        let (_, reopened) = try Project.load(PropertyListEncoder().encode(legacy))
        #expect(reopened == legacy.drawing)
    }

    @Test @MainActor func rotatedImageLayerSurvivesProjectSave() throws {
        let image = try fixture()
        var state = Drawing(image: image)
        state.marks = [
            Mark(
                tool: .image, points: [CGPoint(x: 20, y: 20), CGPoint(x: 100, y: 60)],
                color: [0, 0, 0], width: 1, photo: try EmbeddedImage(image))
        ]
        state.reorient(image, flip: false)
        let (base, restored) = try Project.load(Project.save(image, state))
        #expect(restored == state)
        let result = try restored.render(base)
        #expect(result.width == 100 && result.height == 160)
        #expect(try rgba(result, x: 26, y: 124) == [255, 0, 0, 255])
        #expect(try rgba(result, x: 46, y: 124) == [0, 0, 255, 255])
        state.reorient(image, flip: true)
        let flipped = try state.render(image)
        #expect(try rgba(flipped, x: 54, y: 124) == [0, 0, 255, 255])
        #expect(try rgba(flipped, x: 74, y: 124) == [255, 0, 0, 255])
    }

    @Test @MainActor func cropPreviewIsTransactional() throws {
        let image = try fixture()
        let canvas = Canvas(source: image, drawing: Drawing(image: image))
        let original = canvas.drawing
        canvas.tool = .crop
        canvas.reorient(flip: false)
        #expect(canvas.drawing.crop.size == CGSize(width: 100, height: 160))
        let turned = try canvas.drawing.render(image)
        #expect(try rgba(turned, x: 10, y: 5) == [255, 0, 0, 255])
        canvas.reorient(flip: true)
        #expect(try rgba(canvas.drawing.render(image), x: 10, y: 5) == [0, 0, 255, 255])
        canvas.setCropRatio(1)
        #expect(canvas.cropRect == CGRect(x: 0, y: 30, width: 100, height: 100))
        try canvas.resize(to: CGSize(width: 60, height: 60))
        canvas.endCrop(apply: false)
        #expect(canvas.drawing == original && !canvas.dirty)
        canvas.tool = .crop
        canvas.setCropRatio(1)
        canvas.endCrop(apply: true)
        #expect(canvas.drawing.crop == CGRect(x: 30, y: 0, width: 100, height: 100))
        #expect(try canvas.drawing.render(image).width == 100)
        canvas.undoEdit()
        #expect(canvas.drawing == original)
        canvas.redoEdit()
        #expect(canvas.drawing.output == CGSize(width: 100, height: 100))
    }

    @Test @MainActor func editorWindowEventDelivery() throws {
        let image = try fixture()
        let editor = Editor(image: image)
        let window = editor.panel
        window.alphaValue = 0
        window.orderFront(nil)
        defer { window.orderOut(nil) }
        let canvas = editor.canvas
        window.layoutIfNeeded()
        func event(_ kind: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) throws {
            let p = canvas.convert(CGPoint(x: x, y: y), to: nil)
            let e = try #require(
                NSEvent.mouseEvent(
                    with: kind, location: p, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            window.sendEvent(e)
        }
        canvas.tool = .filled
        canvas.applyStyle(color: .green)
        try event(.leftMouseDown, 20, 20)
        try event(.leftMouseDragged, 80, 60)
        try event(.leftMouseUp, 80, 60)
        #expect(canvas.drawing.marks.count == 1)
        #expect(try rgba(canvas.drawing.render(image), x: 32, y: 27) == [0, 255, 0, 255])
        canvas.tool = .text
        try event(.leftMouseDown, 35, 35)
        try event(.leftMouseUp, 35, 35)
        let input = try #require(window.firstResponder as? NSTextView)
        input.string = "A label"
        #expect(canvas.textView(input, doCommandBy: #selector(NSResponder.insertNewline(_:))))
        #expect(canvas.drawing.marks.last?.text == "A label")
        canvas.undoEdit()
        #expect(canvas.drawing.marks.count == 1)
        canvas.tool = .pixelate
        try event(.leftMouseDown, 50, 40)
        try event(.leftMouseDragged, 95, 72)
        try event(.leftMouseUp, 95, 72)
        #expect(canvas.drawing.marks.last?.tool == .pixelate)
        canvas.tool = .move
        try event(.leftMouseDown, 60, 52)
        try event(.leftMouseUp, 60, 52)
        canvas.chooseVariant(.cover)
        #expect(try rgba(canvas.drawing.render(image), x: 55, y: 44) == [0, 0, 0, 255])
        canvas.tool = .crop
        try event(.leftMouseDown, 15, 20)
        try event(.leftMouseDragged, 100, 80)
        try event(.leftMouseUp, 100, 80)
        #expect(canvas.cropRect == CGRect(x: 15, y: 20, width: 85, height: 60))
        canvas.endCrop(apply: true)
        #expect(try canvas.drawing.render(image).width == 85)
    }
}
