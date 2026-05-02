import Foundation
import Speech
import AVFoundation

@MainActor
@Observable
final class SpeechRecognizer {
    enum RecognizerError: LocalizedError {
        case notAuthorized
        case onDeviceUnavailable
        case engineFailed(String)

        var errorDescription: String? {
            switch self {
            case .notAuthorized:
                return "Microphone or speech recognition permission denied. Open Settings to enable."
            case .onDeviceUnavailable:
                return "On-device speech recognition isn't available on this device. Documentation Layer requires on-device recognition to keep student data private."
            case .engineFailed(let msg):
                return "Audio engine error: \(msg)"
            }
        }
    }

    private(set) var transcript: String = ""
    private(set) var isRecording: Bool = false
    private(set) var lastError: String?

    private let recognizer: SFSpeechRecognizer?
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    init(locale: Locale = Locale(identifier: "en-US")) {
        self.recognizer = SFSpeechRecognizer(locale: locale)
    }

    func requestAuthorization() async -> Bool {
        let speechStatus = await withCheckedContinuation { (cont: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { status in cont.resume(returning: status) }
        }
        guard speechStatus == .authorized else { return false }

        let micGranted = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            AVAudioApplication.requestRecordPermission { granted in cont.resume(returning: granted) }
        }
        return micGranted
    }

    func start() async {
        lastError = nil
        transcript = ""

        guard await requestAuthorization() else {
            lastError = RecognizerError.notAuthorized.errorDescription
            return
        }

        guard let recognizer, recognizer.isAvailable else {
            lastError = RecognizerError.onDeviceUnavailable.errorDescription
            return
        }

        guard recognizer.supportsOnDeviceRecognition else {
            lastError = RecognizerError.onDeviceUnavailable.errorDescription
            return
        }

        do {
            try startEngine(recognizer: recognizer)
            isRecording = true
        } catch {
            lastError = error.localizedDescription
            isRecording = false
        }
    }

    func stop() {
        guard isRecording else { return }
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        isRecording = false

        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startEngine(recognizer: SFSpeechRecognizer) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = true
        self.request = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak request] buffer, _ in
            request?.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()

        task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            Task { @MainActor in
                guard let self else { return }
                if let result {
                    self.transcript = result.bestTranscription.formattedString
                    if result.isFinal {
                        self.stop()
                    }
                }
                if let error {
                    self.lastError = error.localizedDescription
                    self.stop()
                }
            }
        }
    }
}
