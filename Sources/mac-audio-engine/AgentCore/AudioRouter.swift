// AudioRouter.swift

import AVFoundation

final class AudioRouter {
    let engine = AVAudioEngine()
    let inputNode: AVAudioInputNode
    let outputNode: AVAudioOutputNode
    let mainMixer: AVAudioMixerNode

    init() {
        inputNode = engine.inputNode
        outputNode = engine.outputNode
        mainMixer = engine.mainMixerNode
    }

    func configureGraph() throws {
        let format = inputNode.inputFormat(forBus: 0)
        engine.connect(inputNode, to: mainMixer, format: format)
        engine.connect(mainMixer, to: outputNode, format: format)
    }

    func start() throws {
        try engine.start()
        Logger.shared.log("AVAudioEngine started.")
    }

    func stop() {
        engine.stop()
        Logger.shared.log("AVAudioEngine stopped.")
    }

    func tapInput(_ handler: @escaping (AVAudioPCMBuffer, AVAudioTime) -> Void) {
        let format = inputNode.inputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format, block: handler)
    }

    func removeTap() {
        inputNode.removeTap(onBus: 0)
    }

    func currentFormat() -> AVAudioFormat {
        return inputNode.inputFormat(forBus: 0)
    }
}
