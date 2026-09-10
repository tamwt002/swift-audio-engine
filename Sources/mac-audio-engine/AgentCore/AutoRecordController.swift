// AutoRecordController.swift
//
// Drives recording from SoundCloud's actual playback state instead of a
// human pressing record: play starts a file, a track-title change closes
// the current file and opens the next one named after that track, and
// pause/stop closes the file out. See NowPlayingMonitor for how playback
// state is read.
//
// Status is exposed under a lock since playback events land on the main
// queue (via NowPlayingMonitor) while the HTTP server reads it from its own
// connection queue.

import Foundation

final class AutoRecordController {
    private let engine: AudioEngine
    private let monitor: NowPlayingMonitor
    private var currentTrackKey: String?

    private let stateLock = NSLock()
    private var _isPlaying = false
    private var _currentTrack: String?
    private var _completedFiles: [String] = []

    private static let maxHistory = 30

    init(engine: AudioEngine, monitor: NowPlayingMonitor = NowPlayingMonitor()) {
        self.engine = engine
        self.monitor = monitor
    }

    func start() {
        monitor.onChange = { [weak self] state in
            self?.handle(state)
        }
        monitor.start()
        Logger.shared.log("[AutoRecord] Watching Now Playing — press play to start recording.")
    }

    // MARK: - Status

    var isPlaying: Bool { withLock { _isPlaying } }
    var currentTrack: String? { withLock { _currentTrack } }
    var completedFiles: [String] { withLock { _completedFiles } }

    private func withLock<T>(_ body: () -> T) -> T {
        stateLock.lock()
        defer { stateLock.unlock() }
        return body()
    }

    // MARK: - Playback handling

    private func handle(_ state: NowPlayingMonitor.State) {
        withLock { _isPlaying = state.isPlaying }

        guard state.isPlaying else {
            if let path = engine.stopRecording() {
                recordCompleted(path)
                Logger.shared.log("[AutoRecord] Playback paused/stopped — file closed.")
            }
            currentTrackKey = nil
            withLock { _currentTrack = nil }
            return
        }

        let trackKey = [state.artist, state.title]
            .compactMap { $0 }
            .joined(separator: " - ")

        guard !trackKey.isEmpty, trackKey != currentTrackKey else { return }

        if let path = engine.stopRecording() {
            recordCompleted(path)
            Logger.shared.log("[AutoRecord] Track changed — closed previous file.")
        }

        currentTrackKey = trackKey
        do {
            let path = try engine.startRecording(name: trackKey)
            withLock { _currentTrack = trackKey }
            Logger.shared.log("[AutoRecord] Recording \"\(trackKey)\" → \(path)")
        } catch {
            Logger.shared.error("[AutoRecord] Failed to start recording \"\(trackKey)\": \(error)")
        }
    }

    private func recordCompleted(_ path: String) {
        withLock {
            _completedFiles.append(path)
            if _completedFiles.count > Self.maxHistory {
                _completedFiles.removeFirst(_completedFiles.count - Self.maxHistory)
            }
        }
    }
}
