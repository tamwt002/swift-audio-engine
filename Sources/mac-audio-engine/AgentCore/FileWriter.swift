// FileWriter.swift

import Foundation
import AVFoundation

final class FileWriter {
    private var audioFile: AVAudioFile?
    private let fileQueue = DispatchQueue(label: "file.writer.queue")

    func startNewFile(format: AVAudioFormat) throws -> URL {
        let dir = FileManager.default.urls(for: .musicDirectory, in: .userDomainMask).first!
        let filename = "mix-\(Int(Date().timeIntervalSince1970)).wav"
        let url = dir.appendingPathComponent(filename)

        audioFile = try AVAudioFile(forWriting: url, settings: format.settings)
        Logger.shared.log("Started new file at \(url.path)")
        return url
    }

    func write(buffer: AVAudioPCMBuffer) {
        guard let audioFile else { return }
        fileQueue.async {
            do {
                try audioFile.write(from: buffer)
            } catch {
                Logger.shared.error("Error writing audio: \(error)")
            }
        }
    }

    func finish() {
        fileQueue.sync {
            audioFile = nil
        }
        Logger.shared.log("Finished writing file.")
    }
}
