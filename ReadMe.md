# mac-audio-engine

A lightweight macOS audio capture agent written in Swift. It taps a system
audio input, monitors signal level in real time, and can record the stream
to WAV on demand — all controllable over a small HTTP + WebSocket API.

## What it does

- Forces the system's default audio input to a named device (currently
  `BlackHole 2ch` — see [Sources/mac-audio-engine/AgentCore/DeviceManager.swift](Sources/mac-audio-engine/AgentCore/DeviceManager.swift))
  and automatically reinstalls the tap if CoreAudio changes the route
  underneath it.
- Continuously computes RMS / dBFS level from the input stream.
- Records the tapped audio to 32-bit float WAV files on request
  (`~/Desktop/rekordings/mix-<timestamp>.wav`).
- Serves a minimal HTTP API for control and a WebSocket stream for live
  level metering.

## Requirements

- macOS 13+
- Swift 5.9+ (Xcode 15+ or the Swift toolchain)
- [BlackHole](https://existential.audio/blackhole/) (2ch) installed as a
  virtual audio device, or swap the device name in `DeviceManager` for
  whatever input you want to capture from
- A macOS **Multi-Output Device** (Audio MIDI Setup) if you want to route
  system audio into BlackHole while still monitoring through your speakers

## Setup

1. Install BlackHole 2ch.
2. In **Audio MIDI Setup**, create a Multi-Output Device that includes
   BlackHole and your normal output (e.g. built-in speakers).
3. In **System Settings → Sound → Output**, select the Multi-Output Device.
4. Point whatever app you want to capture (DAW, DJ software, browser, etc.)
   at the Multi-Output Device as its output.

## Build & run

```bash
swift build
swift run
```

On start, the agent:
- forces system input to `BlackHole 2ch`
- starts the HTTP server on port `17890`
- starts the WebSocket server on port `17891`

Ports and other constants live in
[Sources/mac-audio-engine/Utils/Config.swift](Sources/mac-audio-engine/Utils/Config.swift).

## HTTP API

| Method | Path              | Description                          |
|--------|-------------------|---------------------------------------|
| GET    | `/levels`         | Current input level (dBFS), as JSON  |
| POST   | `/start-recording`| Start writing input to a WAV file    |
| POST   | `/stop-recording` | Stop recording, returns the file path|

## WebSocket API

Connect to `ws://localhost:17891` to receive a live stream of
`{"level": <dBFS>}` messages at ~20 FPS.

## Project layout

```
Sources/mac-audio-engine/
├── main.swift              # entry point — starts engine + servers
├── AgentCore/
│   ├── AudioEngine.swift   # AVAudioEngine tap lifecycle, route-change recovery
│   ├── AudioRecorder.swift # WAV file writer
│   ├── AudioRouter.swift   # basic input → mixer → output graph
│   ├── AudioMonitor.swift  # RMS/dBFS level calculation
│   ├── DeviceManager.swift # CoreAudio default input device selection
│   └── FileWriter.swift    # generic AVAudioFile writer helper
├── API/
│   ├── HTTPServer.swift    # control endpoints
│   ├── WebSocketServer.swift # live level streaming
│   └── Routes.swift
└── Utils/
    ├── Config.swift
    ├── Logger.swift
    └── RingBuffer.swift
```
