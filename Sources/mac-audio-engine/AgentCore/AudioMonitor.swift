import AVFAudio
import Accelerate

final class AudioMonitor {
    private(set) var lastLevel: Float = -160.0

    func process(buffer: AVAudioPCMBuffer) {
        guard let channelData = buffer.floatChannelData else {
            lastLevel = -160.0
            return
        }

        let channels = Int(buffer.format.channelCount)
        let frameLength = Int(buffer.frameLength)
        if frameLength == 0 {
            lastLevel = -160.0
            return
        }

        var totalSum: Float = 0.0

        // Sum energy across all channels
        for c in 0..<channels {
            var channelSum: Float = 0.0
            let channel = channelData[c]

            vDSP_dotpr(channel, 1, channel, 1, &channelSum, vDSP_Length(frameLength))

            totalSum += channelSum
        }

        // Mean square across ALL samples
        let meanSquare = totalSum / Float(frameLength * channels)

        // RMS
        let rms = sqrt(meanSquare)

        // Convert to dBFS
        let db = 20.0 * log10(rms + 1e-12)

        lastLevel = db.isFinite ? db : -160.0
    }
}
