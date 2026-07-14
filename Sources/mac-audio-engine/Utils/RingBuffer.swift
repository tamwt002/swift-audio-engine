// RingBuffer.swift

import Foundation
import AVFoundation

final class RingBuffer {
    private var buffers: [AVAudioPCMBuffer] = []
    private let lock = NSLock()
    private let maxBuffers: Int

    init(maxBuffers: Int = 256) {
        self.maxBuffers = maxBuffers
    }

    func write(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        if buffers.count >= maxBuffers {
            buffers.removeFirst()
        }
        buffers.append(buffer)
        lock.unlock()
    }

    func readAll() -> [AVAudioPCMBuffer] {
        lock.lock()
        let copy = buffers
        buffers.removeAll()
        lock.unlock()
        return copy
    }
}
