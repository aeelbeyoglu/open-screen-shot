import AppKit
import Vision

enum Recognition {
    static func languages() -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        return (try? request.supportedRecognitionLanguages()) ?? []
    }

    static func read(_ image: CGImage, language: String? = nil) throws -> String {
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.usesLanguageCorrection = true
        if let language { text.recognitionLanguages = [language] }
        else { text.automaticallyDetectsLanguage = true }
        let codes = VNDetectBarcodesRequest()
        codes.symbologies = [.qr]
        try VNImageRequestHandler(cgImage: image).perform([text, codes])
        let lines = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        let qr = (codes.results ?? []).compactMap { $0.payloadStringValue }
        return (lines + qr).joined(separator: "\n")
    }

    @MainActor static func review(_ image: CGImage) async {
        var language: String?
        let choices = languages()
        repeat {
            do {
                let requested = language
                let work = Task.detached(priority: .userInitiated) {
                    try read(image, language: requested)
                }
                let progress = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 310, height: 66),
                                       styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
                progress.isReleasedWhenClosed = false
                progress.title = "Recognize text"
                progress.level = .floating
                progress.hidesOnDeactivate = false
                let spinner = NSProgressIndicator()
                spinner.style = .spinning
                spinner.controlSize = .small
                spinner.startAnimation(nil)
                let cancel = ActionButton("Cancel") { [weak progress] in
                    work.cancel()
                    progress?.orderOut(nil)
                }
                progress.contentView?.embed(row([spinner, label("Reading on this Mac…"), spacer(), cancel]), 16)
                progress.center()
                let delayed = Task {
                    try await Task.sleep(for: .milliseconds(300))
                    if !work.isCancelled && !Task.isCancelled { progress.orderFrontRegardless() }
                }
                let outcome = await work.result
                delayed.cancel()
                progress.orderOut(nil)
                guard !work.isCancelled else { return }
                let result = try outcome.get()
                let languages = popup(["Automatic"] + choices, index: language.flatMap { choices.firstIndex(of: $0) }.map { $0 + 1 } ?? 0)
                let breaks = checkbox("Keep line breaks", true)
                let scroll = NSScrollView()
                scroll.borderType = .bezelBorder
                scroll.hasVerticalScroller = true
                let editor = NSTextView(frame: .init(x: 0, y: 0, width: 400, height: 200))
                editor.isRichText = false
                editor.isAutomaticLinkDetectionEnabled = false
                editor.font = .systemFont(ofSize: 14)
                editor.string = result
                editor.textContainerInset = NSSize(width: 8, height: 8)
                editor.isVerticallyResizable = true
                editor.autoresizingMask = [.width]
                editor.textContainer?.widthTracksTextView = true
                scroll.documentView = editor
                let form = column([scroll.size(410, 224), row([languages, breaks])])
                form.frame.size = form.fittingSize
                let button = alert(result.isEmpty ? "No text or QR code found" : "Recognized text",
                                   "Check the result before copying. Choose a language and use Retry to scan again.",
                                   ["Copy","Retry","Cancel"], accessory: form)
                if button == 1 {
                    let index = languages.indexOfSelectedItem
                    language = index > 0 ? choices[index-1] : nil
                    continue
                }
                if button == 0 {
                    let value = breaks.state == .on ? editor.string : editor.string.components(separatedBy: .newlines).joined(separator: " ")
                    guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(value, forType: .string)
                }
            } catch { report(error) }
            return
        } while true
    }
}
