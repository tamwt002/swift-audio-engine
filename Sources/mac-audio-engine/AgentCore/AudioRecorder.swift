import AVFAudio

final class AudioRecorder {
    private var audioFile: AVAudioFile?
    private let queue = DispatchQueue(label: "audio-recorder-queue")

    @discardableResult
    func startRecording(format: AVAudioFormat, name: String? = nil) throws -> String {
        let fileManager = FileManager.default
        let dir = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
            .appendingPathComponent("rekordings")
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)

        let baseName = name.map(Self.sanitize) ?? "mix-\(Int(Date().timeIntervalSince1970))"
        let url = Self.uniqueURL(in: dir, baseName: baseName)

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
        return url.path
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

    var currentFilePath: String? {
        audioFile?.url.path
    }

    /// Strips characters that are illegal (or awkward) in filenames on
    /// macOS/FAT-formatted USB drives, so a track title can be used directly.
    private static func sanitize(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:*?\"<>|")
        let cleaned = name
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "mix-\(Int(Date().timeIntervalSince1970))" : String(cleaned.prefix(120))
    }

    private static func uniqueURL(in dir: URL, baseName: String) -> URL {
        var candidate = dir.appendingPathComponent("\(baseName).wav")
        var suffix = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent("\(baseName) (\(suffix)).wav")
            suffix += 1
        }
        return candidate
    }
}
