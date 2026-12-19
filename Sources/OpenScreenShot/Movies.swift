import AppKit
import AVKit
import AVFoundation

enum Movies {
    static func segments(_ folder: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("part-") && $0.pathExtension == "mp4" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func combine(_ parts: [URL], in folder: URL) async throws -> URL {
        guard !parts.isEmpty else { throw Notice("No completed recording segments were found.") }
        let timeline = AVMutableComposition()
        guard let video = timeline.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw Notice("Couldn’t create the video timeline.") }
        var audio: [AVMutableCompositionTrack] = []
        var offset = CMTime.zero
        for url in parts {
            let asset = AVURLAsset(url: url)
            guard let source = try await asset.loadTracks(withMediaType: .video).first else {
                throw Notice("A recording segment is unreadable. Completed clips remain in the recovery folder.")
            }
            let range = try await source.load(.timeRange)
            guard range.duration.seconds.isFinite, range.duration.seconds > 0 else { throw Notice("Empty recording segment.") }
            if parts.count == 1 { return url }
            try video.insertTimeRange(range, of: source, at: offset)
            for (index, track) in try await asset.loadTracks(withMediaType: .audio).enumerated() {
                if index == audio.count, let target = timeline.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
                    audio.append(target)
                }
                guard audio.indices.contains(index) else { throw Notice("Couldn’t restore the sound track.") }
                let portion = CMTimeRangeGetIntersection(range, otherRange: try await track.load(.timeRange))
                if portion.duration.seconds > 0 {
                    try audio[index].insertTimeRange(portion, of: track, at: offset + (portion.start - range.start))
                }
            }
            offset = offset + range.duration
        }
        let output = folder.appendingPathComponent("joined-\(UUID()).mp4")
        guard let export = AVAssetExportSession(asset: timeline, presetName: AVAssetExportPresetPassthrough)
        else { throw Notice("Couldn’t assemble the recording.") }
        try await export.export(to: output, as: .mp4)
        return output
    }

    static func trim(_ url: URL, from start: Double, to end: Double, destination: URL) async throws {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard start >= 0, end > start, end <= duration + 0.05 else { throw Notice("Choose an interval within the movie.") }
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality)
        else { throw Notice("Couldn’t start the export.") }
        export.timeRange = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                       end: CMTime(seconds: min(duration, end), preferredTimescale: 600))
        try await export.export(to: destination, as: .mp4)
    }
}

@MainActor final class MovieReview: NSObject, NSWindowDelegate {
    let item: Capture
    let panel = makeWindow("Review recording", width: 800, height: 546)
    let player: AVPlayer
    let source: URL
    let begin = NSTextField(string: "0")
    let end = NSTextField(string: "")
    let status = label("Loading…", size: 12, color: .secondaryLabelColor)
    private var duration = 0.0
    private var job: Task<Void, Never>?
    var onClose: (() -> Void)?
    var onTrim: ((URL) throws -> Void)?

    init(_ item: Capture, url: URL) {
        self.item = item
        self.source = url
        player = AVPlayer(url: url)
        super.init()
        panel.delegate = self
        panel.minSize = NSSize(width: 710, height: 380)
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = .inline
        view.allowsPictureInPicturePlayback = false
        let bar = row([
            label("In"), begin.size(68),
            ActionButton("Set in") { [weak self] in self?.mark(true) },
            label("Out"), end.size(68),
            ActionButton("Set out") { [weak self] in self?.mark(false) },
            label("seconds", size: 12, color: .secondaryLabelColor), spacer(),
            ActionButton("Reset") { [weak self] in self?.reset() }
        ])
        let drag = DragImage()
        drag.image = icon("arrow.up.doc", "Drag original", 22)
        drag.toolTip = "Drag the complete recording"
        drag.item = item
        let actions = row([
            drag.size(30, 28), status, spacer(),
            ActionButton("Save original…") { [weak self] in
                guard let self, let url = savePanel(self.item.name, type: .mpeg4Movie) else { return }
                do { try self.item.export(to: url) } catch { report(error) }
            },
            ActionButton("Cancel export") { [weak self] in self?.job?.cancel() },
            ActionButton("Trim to new clip") { [weak self] in self?.trim() }.glass()
        ])
        panelBody([view, bar, actions], in: panel.contentView!)
        Task { [weak self] in
            do {
                let time = try await AVURLAsset(url: url).load(.duration)
                self?.duration = time.seconds
                self?.reset()
            } catch { report(error) }
        }
    }

    private func reset() {
        begin.stringValue = "0"
        end.stringValue = String(format: "%.3f", duration)
        status.stringValue = String(format: "%.1f s • MP4", duration)
    }

    private func mark(_ first: Bool) {
        player.pause()
        (first ? begin : end).stringValue = String(format: "%.3f", player.currentTime().seconds)
    }

    private func trim() {
        guard job == nil, duration > 0 else { return }
        player.pause()
        let target = source.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Temporary/trim-\(UUID()).mp4")
        status.stringValue = "Exporting…"
        let a = begin.doubleValue, b = end.doubleValue
        job = Task {
            defer { self.job = nil; try? FileManager.default.removeItem(at: target) }
            do {
                try await Movies.trim(source, from: a, to: b, destination: target)
                try Task.checkCancellation()
                try onTrim?(target)
                status.stringValue = "New clip ready"
            } catch {
                status.stringValue = "Original unchanged"
                if !Task.isCancelled { report(error) }
            }
        }
    }

    func windowWillClose(_ notification: Notification) {
        player.pause()
        job?.cancel()
        onClose?()
    }
}
