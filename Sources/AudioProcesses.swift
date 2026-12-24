import CoreAudio
import Foundation
import os

let log = Logger(subsystem: "local.cutduck", category: "app")
let systemObject = AudioObjectID(kAudioObjectSystemObject)

func propertyAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                               mElement: kAudioObjectPropertyElementMain)
}

func readUInt32(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
    var address = propertyAddress(selector), value: UInt32 = 0, size: UInt32 = 4
    return AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr ? value : nil
}

func readString(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
    var address = propertyAddress(selector), value: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr else { return nil }
    return value?.takeRetainedValue() as String?
}

/// Finds an app's audio processes by where they live on disk. Browsers play sound from
/// helper processes, and Dia's helper shares its bundle ID with Arc's, so IDs won't do.
final class AudioProcesses {
    private var paths: [AudioObjectID: String] = [:]

    func refresh() {
        var address = propertyAddress(kAudioHardwarePropertyProcessObjectList), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(systemObject, &address, 0, nil, &size) == noErr else { return }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / 4)
        guard AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &ids) == noErr else { return }
        ids = Array(ids.prefix(Int(size) / 4))
        var next: [AudioObjectID: String] = [:]
        for id in ids {
            if let known = paths[id] { next[id] = known; continue }
            guard let pid = readUInt32(id, kAudioProcessPropertyPID) else { continue }
            var buffer = [CChar](repeating: 0, count: 4096)
            if proc_pidpath(Int32(bitPattern: pid), &buffer, 4096) > 0 { next[id] = String(cString: buffer) }
        }
        paths = next
    }

    func objects(of app: String) -> [AudioObjectID] {
        paths.filter { $0.value.contains("/\(app).app/") }.keys.sorted()
    }

    func isPlaying(_ app: String) -> Bool {
        objects(of: app).contains { readUInt32($0, kAudioProcessPropertyIsRunningOutput) == 1 }
    }
}
