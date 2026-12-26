import Foundation
import Speech
import AVFoundation

enum VoicePermission { case unknown, granted, denied, unavailable }

/// Live speech-to-text for dictating tasks. Waits for a long pause before finishing, so you can think between items.
@MainActor
final class SpeechCapture: ObservableObject {
    @Published var permission: VoicePermission = .unknown
    @Published var isListening = false
    @Published var transcript = ""
    @Published var levels: [Float] = Array(repeating: 0, count: 36)
    @Published var level: Float = 0
    @Published var errorMessage: String?

    var onFinished: ((String) -> Void)?

    private let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var silenceTimer: Timer?
    private var finishedDelivered = false
    private var committed = ""
    private var current = ""
    private var generation = 0
    private var restarts = 0

    init() { refreshPermission() }

    func refreshPermission() {
        guard recognizer?.isAvailable ?? false || SFSpeechRecognizer.authorizationStatus() == .notDetermined else { permission = .unavailable; return }
        let speech = SFSpeechRecognizer.authorizationStatus()
        let mic = AVAudioApplication.shared.recordPermission
        switch (speech, mic) {
        case (.authorized, .granted): permission = .granted
        case (.denied, _), (.restricted, _), (_, .denied): permission = .denied
        default: permission = .unknown
        }
    }

    func requestPermission() async -> Bool {
        let speechOK = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
        let micOK = await AVAudioApplication.requestRecordPermission()
        refreshPermission()
        return speechOK && micOK
    }

    func start() async {
        guard !isListening else { return }
        errorMessage = nil
        if permission != .granted { guard await requestPermission() else { return } }
        guard let recognizer, recognizer.isAvailable else { permission = .unavailable; errorMessage = "Speech recognition isn't available right now. You can type instead."; return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            transcript = ""; committed = ""; current = ""; finishedDelivered = false; restarts = 0
            let input = engine.inputNode
            guard input.outputFormat(forBus: 0).sampleRate > 0 else { errorMessage = "No microphone input is available."; return }
            beginRecognition()
            engine.prepare(); try engine.start()
            isListening = true
        } catch {
            errorMessage = "Couldn't start listening: \(error.localizedDescription)"
            teardown()
        }
    }

    /// (Re)starts a recognition request on the running microphone. The recogniser ends a request after a
    /// pause; we keep what it heard and carry on, so a list spoken with pauses isn't cut short.
    private func beginRecognition() {
        guard let recognizer else { return }
        generation += 1
        let gen = generation
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        request = req
        let input = engine.inputNode
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: input.outputFormat(forBus: 0), block: Self.tapBlock(request: req, onLevel: { [weak self] l in
            Task { @MainActor in self?.push(level: l) }
        }))
        task = recognizer.recognitionTask(with: req, resultHandler: Self.resultHandler { [weak self] text, final, error in
            Task { @MainActor in self?.handle(text: text, final: final, error: error, generation: gen) }
        })
    }

    /// Stops capture and delivers whatever was heard.
    func stop() {
        guard isListening else { return }
        let text = transcript
        teardown()
        deliver(text)
    }
    func cancel() { teardown(); transcript = "" }

    // MARK: internals

    private func handle(text: String?, final: Bool, error: Error?, generation gen: Int) {
        guard gen == generation, isListening else { return }
        if let text, !text.isEmpty {
            current = text
            transcript = [committed, current].filter { !$0.isEmpty }.joined(separator: " ")
            silenceTimer?.invalidate()
            silenceTimer = Timer.scheduledTimer(withTimeInterval: 4.0, repeats: false) { [weak self] _ in Task { @MainActor in self?.stop() } }
        }
        if final || error != nil {
            committed = transcript; current = ""
            restarts += 1
            if restarts > 30 { stop(); return }
            request?.endAudio(); task?.cancel()
            beginRecognition()
        }
    }
    private func deliver(_ text: String) {
        guard !finishedDelivered else { return }
        finishedDelivered = true
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { onFinished?(text.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }
    private func teardown() {
        silenceTimer?.invalidate(); silenceTimer = nil
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        generation += 1
        request?.endAudio(); task?.cancel(); request = nil; task = nil
        isListening = false; level = 0
        levels = Array(repeating: 0, count: levels.count)
    }
    private func push(level l: Float) {
        guard isListening else { return }
        level = l; levels.removeFirst(); levels.append(l)
    }

    nonisolated private static func tapBlock(request: SFSpeechAudioBufferRecognitionRequest, onLevel: @escaping @Sendable (Float) -> Void) -> AVAudioNodeTapBlock {
        { buffer, _ in
            request.append(buffer)
            guard let ch = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength); guard n > 0 else { return }
            var sum: Float = 0
            for i in 0..<n { sum += ch[i] * ch[i] }
            let rms = sqrt(sum / Float(n))
            onLevel(min(1, max(0, (20 * log10(max(rms, 0.000_01)) + 50) / 50)))
        }
    }
    nonisolated private static func resultHandler(_ cb: @escaping @Sendable (String?, Bool, Error?) -> Void) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in cb(result?.bestTranscription.formattedString, result?.isFinal ?? false, error) }
    }
}
