// Logger.swift

import Foundation

final class Logger {
    static let shared = Logger()

    private let queue = DispatchQueue(label: "logger.queue")

    func log(_ message: String) {
        queue.async {
            print("[INFO] \(Self.timestamp()) \(message)")
        }
    }

    func error(_ message: String) {
        queue.async {
            fputs("[ERROR] \(Self.timestamp()) \(message)\n", stderr)
        }
    }

    private static func timestamp() -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df.string(from: Date())
    }
}
