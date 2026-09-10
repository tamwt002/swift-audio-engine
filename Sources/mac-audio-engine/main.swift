//
//  main.swift
//  mac-audio-engine
//

import Foundation

// Disable stdout buffering so logs reach the parent process immediately
setbuf(stdout, nil)

let engine = AudioEngine()
let autoRecorder = AutoRecordController(engine: engine)

print("[INFO] \(Date()) Starting mac-audio-engine…")

do {
    // Start audio engine
    try engine.start()

    // Start HTTP server
    let httpServer = HTTPServer(engine: engine, autoRecorder: autoRecorder)
    try httpServer.start()

    // Start WebSocket server
    let wsServer = WebSocketServer(engine: engine)
    try wsServer.start()

    // Watch SoundCloud's play/pause + track title and record automatically
    autoRecorder.start()

    print("[INFO] \(Date()) Engine, HTTP server, and WebSocket server started.")
    print("[INFO] Console: http://localhost:\(Config.httpPort)")

    // Keep the process alive
    RunLoop.main.run()

} catch {
    print("[ERROR] Failed to start engine or servers: \(error)")
    exit(1)
}
