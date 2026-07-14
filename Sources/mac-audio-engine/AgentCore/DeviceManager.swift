import Foundation
import CoreAudio

final class DeviceManager {

    func forceInputDevice(named targetName: String) {
        guard let deviceID = findDeviceID(named: targetName) else {
            print("[DeviceManager] Could not find device named \(targetName)")
            return
        }

        var mutableDeviceID = deviceID
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            UInt32(MemoryLayout<AudioDeviceID>.size),
            &mutableDeviceID
        )

        if status == noErr {
            print("[DeviceManager] Successfully set input device to \(targetName)")
        } else {
            print("[DeviceManager] Failed to set input device. OSStatus = \(status)")
        }
    }

    private func findDeviceID(named targetName: String) -> AudioDeviceID? {
        let devices = getAllAudioDevices()
        for id in devices {
            if getDeviceName(id) == targetName {
                return id
            }
        }
        return nil
    }

    private func getAllAudioDevices() -> [AudioDeviceID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize
        )

        let deviceCount = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: deviceCount)

        AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &deviceIDs
        )

        return deviceIDs
    }

    private func getDeviceName(_ id: AudioDeviceID) -> String {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var name: CFString = "" as CFString
        var dataSize = UInt32(MemoryLayout<CFString>.size)

        let status = AudioObjectGetPropertyData(
            id,
            &address,
            0,
            nil,
            &dataSize,
            &name
        )

        if status == noErr {
            return name as String
        } else {
            return ""
        }
    }
}
