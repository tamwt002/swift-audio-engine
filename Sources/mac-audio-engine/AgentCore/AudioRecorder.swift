import AVFAudio

final class AudioRecorder {
    private var audioFile: AVAudioFile?
    private let queue = DispatchQueue(label: "audio-recorder-queue")

    func startRecording(format: AVAudioFormat) throws {
        let fileManager = FileManager.default
        let dir = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
            .appendingPathComponent("rekordings")
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)

        let filename = "mix-\(Int(Date().timeIntervalSince1970)).wav"
        let url = dir.appendingPathComponent(filename)

        // Write 16-bit PCM WAV — AVAudioFile converts from the tap's native
        // Float32 buffers automatically, and 16-bit PCM is what CDJ players
        // (and DJ gear generally) expect on a USB.
        let outputSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false
        ]
        let file = try AVAudioFile(forWriting: url, settings: outputSettings)
        print("[Recorder] Started recording to \(url.path)")
        print("[Recorder] Source: \(format) → File processing: \(file.processingFormat)")
        audioFile = file
    }

    func stopRecording() -> String? {
        let path = audioFile?.url.path
        audioFile = nil
        if let path {
            print("[Recorder] Stopped recording. File: \(path)")
        }
        return path
    }

    func append(buffer: AVAudioPCMBuffer) {
        guard let file = audioFile else { return }
        queue.async {
            do {
                try file.write(from: buffer)
            } catch {
                print("[Recorder] Error writing buffer: \(error)")
            }
        }
    }

    var isRecording: Bool {
        audioFile != nil
    }
}
