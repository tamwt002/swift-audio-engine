// NowPlayingMonitor.swift
//
// Reads the system-wide "Now Playing" info (title/artist/playback state)
// that macOS surfaces in Control Center — the same data SoundCloud in a
// browser tab feeds in via the standard MediaSession API. There's no public
// API for reading it back out, so this loads the private MediaRemote
// framework at runtime and calls into it via dlsym-style function pointers,
// the same technique several community now-playing tools use. Because it's
// undocumented and private, Apple could change or break it in a future
// macOS release.

import Foundation

final class NowPlayingMonitor {
    struct State: Equatable {
        var title: String?
        var artist: String?
        var isPlaying: Bool
    }

    private typealias GetNowPlayingInfoFn = @convention(c) (DispatchQueue, @escaping @convention(block) ([String: Any]) -> Void) -> Void
    private typealias GetIsPlayingFn = @convention(c) (DispatchQueue, @escaping @convention(block) (Bool) -> Void) -> Void
    private typealias RegisterFn = @convention(c) (DispatchQueue) -> Void

    private var getNowPlayingInfo: GetNowPlayingInfoFn?
    private var getIsPlaying: GetIsPlayingFn?
    private let callbackQueue = DispatchQueue(label: "now-playing-monitor")

    private(set) var state = State(title: nil, artist: nil, isPlaying: false)
    var onChange: ((State) -> Void)?

    func start() {
        guard let bundle = CFBundleCreate(
            kCFAllocatorDefault,
            NSURL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework")
        ) else {
            Logger.shared.error("[NowPlaying] Could not load MediaRemote.framework")
            return
        }

        guard
            let infoPtr = CFBundleGetFunctionPointerForName(bundle, "MRMediaRemoteGetNowPlayingInfo" as CFString),
            let playingPtr = CFBundleGetFunctionPointerForName(bundle, "MRMediaRemoteGetNowPlayingApplicationIsPlaying" as CFString),
            let registerPtr = CFBundleGetFunctionPointerForName(bundle, "MRMediaRemoteRegisterForNowPlayingNotifications" as CFString)
        else {
            Logger.shared.error("[NowPlaying] Could not resolve MediaRemote symbols — macOS may have changed the private API.")
            return
        }

        getNowPlayingInfo = unsafeBitCast(infoPtr, to: GetNowPlayingInfoFn.self)
        getIsPlaying = unsafeBitCast(playingPtr, to: GetIsPlayingFn.self)
        let register = unsafeBitCast(registerPtr, to: RegisterFn.self)
        register(callbackQueue)

        let center = DistributedNotificationCenter.default()
        center.addObserver(
            self, selector: #selector(handleNotification),
            name: Notification.Name("kMRMediaRemoteNowPlayingInfoDidChangeNotification"), object: nil
        )
        center.addObserver(
            self, selector: #selector(handleNotification),
            name: Notification.Name("kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification"), object: nil
        )

        refresh()
    }

    @objc private func handleNotification() {
        refresh()
    }

    private func refresh() {
        guard let getNowPlayingInfo, let getIsPlaying else { return }
        let queue = callbackQueue

        getNowPlayingInfo(queue) { [weak self] info in
            guard let self else { return }
            let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String
            let artist = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String

            getIsPlaying(queue) { isPlaying in
                let newState = State(title: title, artist: artist, isPlaying: isPlaying)
                DispatchQueue.main.async {
                    guard newState != self.state else { return }
                    self.state = newState
                    self.onChange?(newState)
                }
            }
        }
    }
}
