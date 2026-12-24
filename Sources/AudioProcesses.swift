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

/// Knows which running audio processes belong to CapCut and which to music apps.
final class AudioProcesses {
    private struct Owner { let app: String; let bundleID: String; let isMusic: Bool }
    private var owners: [AudioObjectID: Owner] = [:]

    func refresh() {
        var address = propertyAddress(kAudioHardwarePropertyProcessObjectList), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(systemObject, &address, 0, nil, &size) == noErr else { return }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / 4)
        guard AudioObjectGetPropertyData(systemObject, &address, 0, nil, &size, &ids) == noErr else { return }
        var next: [AudioObjectID: Owner] = [:]
        for id in ids.prefix(Int(size) / 4) {
            if let known = owners[id] { next[id] = known; continue }
            guard let pid = readUInt32(id, kAudioProcessPropertyPID) else { continue }
            next[id] = Self.owner(of: pid_t(bitPattern: pid))
        }
        owners = next
    }

    var capCut: [AudioObjectID] { owners.filter { $0.value.app == "CapCut" }.keys.sorted() }
    /// Music apps whose sound has to be tapped: all but the players lowered by their own volume.
    var music: [AudioObjectID] {
        owners.filter { $0.value.isMusic && !selfLowered.contains($0.value.bundleID) }.keys.sorted()
    }
    var selfLowered: Set<String> = []

    func isPlaying(_ id: AudioObjectID) -> Bool { readUInt32(id, kAudioProcessPropertyIsRunningOutput) == 1 }

    /// Names of the music apps with their audio output open.
    var playingMusic: String {
        Set(music.filter(isPlaying).compactMap { owners[$0]?.app }).sorted().joined(separator: ", ")
    }

    /// Browsers play sound from helper processes inside the app, so the outermost .app is the
    /// owner. Safari's helper lives in the system instead, and macOS knows whom it works for.
    private static func owner(of pid: pid_t) -> Owner? {
        var file = path(of: pid)
        if !file.contains(".app/"), let responsible = responsiblePID?(pid), responsible > 0 { file = path(of: responsible) }
        guard let end = file.range(of: ".app/") else { return nil }
        let url = URL(fileURLWithPath: String(file[..<end.lowerBound]) + ".app")
        let name = url.deletingPathExtension().lastPathComponent
        let info = Bundle(url: url)
        let category = info?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String
        return Owner(app: name, bundleID: info?.bundleIdentifier ?? "",
                     isMusic: MusicApps.matches(bundleID: info?.bundleIdentifier ?? "", name: name, category: category))
    }

    private static func path(of pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: 4096)
        return proc_pidpath(pid, &buffer, 4096) > 0 ? String(cString: buffer) : ""
    }

    private static let responsiblePID: (@convention(c) (pid_t) -> pid_t)? =
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid")
            .map { unsafeBitCast($0, to: (@convention(c) (pid_t) -> pid_t).self) }
}
