import AVFAudio

final class AudioEngine {
    private let engine = AVAudioEngine()
    private let monitor = AudioMonitor()
    private let recorder = AudioRecorder()
    private let deviceManager = DeviceManager()

    private let inputBus: AVAudioNodeBus = 0

    // The format the tap was last installed with — used for recording so it
    // always matches what's actually flowing through the tap, instead of a
    // second, possibly-stale query of inputFormat(forBus:).
    private var tapFormat: AVAudioFormat?

    private var configChangeObserver: NSObjectProtocol?

    func start() throws {
        // Force system input to BlackHole
        deviceManager.forceInputDevice(named: "BlackHole 2ch")

        installTapAndStart()

        // macOS finishes switching the default input device asynchronously.
        // When that lands, CoreAudio fires a hardware route change and
        // AVAudioEngine silently stops itself — without this observer the
        // tap goes dead (no more buffers) while the app still believes it's
        // recording, producing header-only WAV files. Reinstall the tap
        // against the new format and restart whenever that happens.
        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            print("[AudioEngine] Configuration changed — reinstalling tap and restarting.")
            self.engine.inputNode.removeTap(onBus: self.inputBus)
            self.installTapAndStart()
        }
    }

    private func installTapAndStart() {
        let inputNode = engine.inputNode
        let inputFormat = inputNode.inputFormat(forBus: inputBus)
        tapFormat = inputFormat

        print("[AudioEngine] Input format: \(inputFormat)")

        inputNode.installTap(onBus: inputBus,
                             bufferSize: 1024,
                             format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            self.monitor.process(buffer: buffer)
            if self.recorder.isRecording {
                self.recorder.append(buffer: buffer)
            }
        }

        do {
            try engine.start()
            print("[INFO] AVAudioEngine started.")
        } catch {
            print("[ERROR] Failed to (re)start AVAudioEngine: \(error)")
        }
    }

    func stop() {
        if let configChangeObserver {
            NotificationCenter.default.removeObserver(configChangeObserver)
            self.configChangeObserver = nil
        }
        engine.stop()
        engine.inputNode.removeTap(onBus: inputBus)
    }

    func currentLevel() -> Float {
        monitor.lastLevel
    }

    @discardableResult
    func startRecording(name: String? = nil) throws -> String {
        guard let format = tapFormat else {
            throw NSError(domain: "AudioEngine", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Engine has no active input format — is it running?"
            ])
        }
        return try recorder.startRecording(format: format, name: name)
    }

    func stopRecording() -> String? {
        recorder.stopRecording()
    }

    var isRecording: Bool {
        recorder.isRecording
    }

    var currentRecordingPath: String? {
        recorder.currentFilePath
    }
}
