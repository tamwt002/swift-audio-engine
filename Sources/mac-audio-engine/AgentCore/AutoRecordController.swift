// AutoRecordController.swift
//
// Drives recording from SoundCloud's actual playback state instead of a
// human pressing record: play starts a file, a track-title change closes
// the current file and opens the next one named after that track, and
// pause/stop closes the file out. See NowPlayingMonitor for how playback
// state is read.

import Foundation

final class AutoRecordController {
    private let engine: AudioEngine
    private let monitor: NowPlayingMonitor
    private var currentTrackKey: String?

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

    private func handle(_ state: NowPlayingMonitor.State) {
        guard state.isPlaying else {
            if engine.stopRecording() != nil {
                Logger.shared.log("[AutoRecord] Playback paused/stopped — file closed.")
            }
            currentTrackKey = nil
            return
        }

        let trackKey = [state.artist, state.title]
            .compactMap { $0 }
            .joined(separator: " - ")

        guard !trackKey.isEmpty, trackKey != currentTrackKey else { return }

        if engine.stopRecording() != nil {
            Logger.shared.log("[AutoRecord] Track changed — closed previous file.")
        }

        currentTrackKey = trackKey
        do {
            let path = try engine.startRecording(name: trackKey)
            Logger.shared.log("[AutoRecord] Recording \"\(trackKey)\" → \(path)")
        } catch {
            Logger.shared.error("[AutoRecord] Failed to start recording \"\(trackKey)\": \(error)")
        }
    }
}
