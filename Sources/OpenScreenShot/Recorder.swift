import AppKit
import ScreenCaptureKit
import AVFoundation

struct RecordOptions {
    var microphoneID: String?
    var audio = false
    var cursor = true
    var privateMode = false

    @MainActor static func choose(for target: Target, historyOff: Bool) async throws -> RecordOptions? {
        let (_, config) = try await ScreenSource.prepare(target, video: true)
        let mic = checkbox("Microphone")
        let audio = checkbox("Computer audio")
        let cursor = checkbox("Show pointer", true)
        let ephemeral = checkbox("Private recording", historyOff)
        ephemeral.isEnabled = !historyOff
        let form = column([mic, audio, cursor, ephemeral])
        form.frame.size = form.fittingSize
        let width = config.width, height = config.height
        let prompt = """
        \(width) × \(height) px · 30 fps · H.264 MP4

        Computer audio can include other windows of the same app. Recording uses temporary disk space. Private clips skip history and are removed on quit.
        """
        guard alert("Record this selection?", prompt, ["Start recording", "Cancel"], accessory: form) == 0 else { return nil }
        var result = RecordOptions(audio: audio.state == .on, cursor: cursor.state == .on, privateMode: ephemeral.state == .on)
        if mic.state == .on {
            guard await AVCaptureDevice.requestAccess(for: .audio) else {
                throw Notice("Allow microphone access in System Settings or start a new recording with the microphone off.")
            }
            guard let device = AVCaptureDevice.default(for: .audio) else { throw Notice("No microphone is available.") }
            result.microphoneID = device.uniqueID
        }
        return result
    }
}

@MainActor final class Recorder: NSObject, SCRecordingOutputDelegate, SCStreamDelegate {
    enum Phase { case starting, active, closing, paused, exporting, done }
    enum Finish { case stop, pause, discard, restart }
    let target: Target
    let options: RecordOptions
    let folder: URL
    private var part = 0
    private var elapsed: TimeInterval = 0
    private var stream: SCStream?
    private var output: SCRecordingOutput?
    private var monitor: Timer?
    private var timeout: Task<Void, Never>?
    private(set) var phase: Phase = .starting
    private var intention: Finish = .stop
    private var interruption: String?
    var didFinish: ((URL?, Error?) -> Void)?
    var didChange: ((String) -> Void)?
    private let controls = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 482, height: 58),
                                   styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
                                   backing: .buffered, defer: false)
    private let timeLabel = label("Preparing…", size: 13, weight: .semibold)
    private lazy var pause = ActionButton("Pause", "pause.fill") { [weak self] in self?.toggle() }
    private lazy var stopButton = ActionButton("Stop", "stop.fill") { [weak self] in self?.stop() }
    private lazy var restart = ActionButton("", "arrow.clockwise", hint: "Restart") { [weak self] in self?.confirm(.restart) }
    private lazy var discard = ActionButton("", "trash", hint: "Discard") { [weak self] in self?.confirm(.discard) }

    init(_ target: Target, options: RecordOptions, root: URL) {
        self.target = target
        self.options = options
        folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        super.init()
        controls.titleVisibility = .hidden
        controls.titlebarAppearsTransparent = true
        controls.isMovableByWindowBackground = true
        controls.isReleasedWhenClosed = false
        controls.hidesOnDeactivate = false
        controls.level = .floating
        controls.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let sources = [options.audio ? "Audio" : "", options.microphoneID == nil ? "" : "Mic"].filter { !$0.isEmpty }
        let sound = label(sources.isEmpty ? "Silent" : sources.joined(separator: " + "), size: 11, color: .secondaryLabelColor)
        stopButton.glass().bezelColor = .systemRed
        controls.contentView?.embed(row([column([timeLabel, sound], gap: 1), spacer(), pause, stopButton, restart, discard]), 12)
        if let screen = target.screen {
            controls.setFrameOrigin(CGPoint(x: screen.visibleFrame.midX - 241, y: screen.visibleFrame.minY + 24))
        }
    }

    func show() { controls.orderFrontRegardless() }

    func start() {
        show()
        phase = .starting
        updateControls()
        Task {
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
                guard freeSpace() > 250_000_000 else { throw Notice("Free at least 250 MB before recording.") }
                let (filter, config) = try await ScreenSource.prepare(target, video: true)
                guard phase == .starting else { return }
                if let id = options.microphoneID {
                    guard AVCaptureDevice(uniqueID: id)?.isConnected == true else { throw Notice("The microphone disconnected.") }
                    config.captureMicrophone = true
                    config.microphoneCaptureDeviceID = id
                }
                config.capturesAudio = options.audio
                config.excludesCurrentProcessAudio = true
                config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
                config.showsCursor = options.cursor
                let settings = SCRecordingOutputConfiguration()
                part += 1
                settings.outputURL = folder.appendingPathComponent(String(format: "part-%06d.mp4", part))
                settings.outputFileType = .mp4
                settings.videoCodecType = .h264
                let writer = SCRecordingOutput(configuration: settings, delegate: self)
                let source = SCStream(filter: filter, configuration: config, delegate: self)
                try source.addRecordingOutput(writer)
                stream = source
                output = writer
                try await source.startCapture()
                guard phase == .starting, source === stream else { return }
                phase = .active
                monitor = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak owner = self] _ in
                    MainActor.assumeIsolated { owner?.tick() }
                }
                tick()
            } catch {
                if phase != .done { fail(error) }
            }
        }
    }

    private func freeSpace() -> Int64 {
        (try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage) ?? Int64.max
    }

    private func tick() {
        guard phase == .active else { return }
        if target.screen == nil { interrupt("The selected display changed.") }
        else if let id = options.microphoneID, AVCaptureDevice(uniqueID: id)?.isConnected != true { interrupt("The selected microphone disconnected.") }
        else if freeSpace() < 100_000_000 { interrupt("Recording stopped because disk space is low.") }
        updateControls()
    }

    private func updateControls() {
        let seconds = output?.recordedDuration.seconds ?? 0
        let count = Int(elapsed + (seconds.isFinite ? max(0, seconds) : 0))
        let clock = String(format: "%02d:%02d", count / 60, count % 60)
        let active = phase == .active || phase == .paused
        switch phase {
        case .starting: timeLabel.stringValue = "Preparing…"
        case .active: timeLabel.stringValue = "● \(clock)"
        case .paused: timeLabel.stringValue = "Paused \(clock)"
        case .closing, .exporting: timeLabel.stringValue = "Finalizing…"
        case .done: timeLabel.stringValue = ""
        }
        timeLabel.textColor = phase == .active ? .systemRed : .labelColor
        for button in [pause, stopButton, restart, discard] { button.isEnabled = active }
        pause.title = phase == .paused ? "Resume" : "Pause"
        pause.image = icon(phase == .paused ? "play.fill" : "pause.fill", pause.title)
        didChange?(timeLabel.stringValue)
    }

    func toggle() {
        if phase == .paused { start() }
        else if phase == .active { finish(.pause) }
    }
    func stop() { finish(.stop) }
    func interrupt(_ reason: String) {
        interruption = reason
        if phase == .starting { fail(Notice(reason)) }
        else if phase == .closing { intention = .stop }
        else { stop() }
    }

    private func confirm(_ action: Finish) {
        let verb = action == .discard ? "Discard" : "Restart"
        if alert("\(verb) recording?", "This take will be removed.", [verb, "Cancel"], style: .warning) == 0 { finish(action) }
    }

    private func finish(_ action: Finish) {
        guard phase == .active || phase == .paused else { return }
        intention = action
        monitor?.invalidate()
        if phase == .paused { settle(); return }
        phase = .closing
        updateControls()
        guard let source = stream else { fail(Notice("The recording stream is missing.")); return }
        scheduleTimeout()
        Task {
            do { try await source.stopCapture() }
            catch { if self.stream === source && phase == .closing { interruption = error.localizedDescription } }
        }
    }

    private func scheduleTimeout() {
        timeout?.cancel()
        timeout = Task {
            try? await Task.sleep(for: .seconds(20))
            if !Task.isCancelled && phase == .closing { fail(Notice("The recorder did not finish writing the movie.")) }
        }
    }

    private func settle() {
        timeout?.cancel()
        monitor?.invalidate()
        if let seconds = output?.recordedDuration.seconds, seconds.isFinite { elapsed += max(0, seconds) }
        stream = nil; output = nil
        switch intention {
        case .pause: phase = .paused; updateControls()
        case .stop:
            phase = .exporting
            updateControls()
            Task {
                do {
                    let movie = try await Movies.combine(Movies.segments(folder), in: folder)
                    complete(movie, interruption.map { Notice($0) })
                } catch { fail(error) }
            }
        case .discard, .restart:
            do {
                try FileManager.default.removeItem(at: folder)
                if intention == .restart { elapsed = 0; part = 0; intention = .stop; start() }
                else { complete(nil, nil) }
            } catch { fail(error) }
        }
    }

    private func fail(_ error: Error) {
        guard phase != .done else { return }
        if let source = stream { Task { try? await source.stopCapture() } }
        complete(nil, error)
    }

    private func complete(_ movie: URL?, _ error: Error?) {
        phase = .done
        timeout?.cancel()
        monitor?.invalidate()
        stream = nil; output = nil
        controls.orderOut(nil)
        didFinish?(movie, error)
    }

    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        Task { @MainActor in
            guard recordingOutput === self.output else { return }
            if self.phase != .closing { self.intention = .stop }
            self.settle()
        }
    }
    nonisolated func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        Task { @MainActor in
            if recordingOutput === self.output { self.fail(error) }
        }
    }
    nonisolated func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            guard stream === self.stream, self.phase != .done else { return }
            self.interruption = error.localizedDescription
            self.intention = .stop
            self.phase = .closing
            self.updateControls()
            self.scheduleTimeout()
        }
    }
}
