import AudioToolbox
import CoreAudio
import Foundation

func defaultOutputUID() -> String? {
    readUInt32(systemObject, kAudioHardwarePropertyDefaultOutputDevice)
        .flatMap { readString($0, kAudioDevicePropertyDeviceUID) }
}

/// Listens to some processes' sound through a private device paired with the current output.
final class ProcessTap {
    let objects: [AudioObjectID]
    let deviceUID: String
    private(set) var sampleRate = 48_000.0
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var aggregate = AudioObjectID(kAudioObjectUnknown)
    private var ioProc: AudioDeviceIOProcID?
    private let beats = UnsafeMutablePointer<UInt64>.allocate(capacity: 1)  // bumped by the audio thread
    private var lastBeats: UInt64 = 0
    private var lastBeatAt = ProcessInfo.processInfo.systemUptime

    /// Nil if macOS refuses any step. `render` runs on the realtime audio thread.
    init?(_ objects: [AudioObjectID], mute: CATapMuteBehavior, prepare: (Double) -> Void = { _ in },
          render: @escaping (UnsafePointer<AudioBufferList>, UnsafeMutablePointer<AudioBufferList>) -> Void) {
        guard let uid = defaultOutputUID() else { return nil }
        self.objects = objects
        deviceUID = uid
        beats.initialize(to: 0)
        let beats = self.beats
        let description = CATapDescription(stereoMixdownOfProcesses: objects)
        description.name = "CutDuck"
        description.isPrivate = true
        description.muteBehavior = mute
        guard ok("tap", AudioHardwareCreateProcessTap(description, &tap)) else { return nil }
        let composition: [String: Any] = [
            kAudioAggregateDeviceNameKey: "CutDuck",
            kAudioAggregateDeviceUIDKey: "local.cutduck." + UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: uid,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: uid]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: description.uuid.uuidString,
                                               kAudioSubTapDriftCompensationKey: true]],
        ]
        guard ok("device", AudioHardwareCreateAggregateDevice(composition as CFDictionary, &aggregate)) else { return nil }
        var address = propertyAddress(kAudioDevicePropertyNominalSampleRate), size: UInt32 = 8
        AudioObjectGetPropertyData(aggregate, &address, 0, nil, &size, &sampleRate)
        prepare(sampleRate)
        guard ok("callback", AudioDeviceCreateIOProcIDWithBlock(&ioProc, aggregate, nil) { _, input, _, output, _ in
            beats.pointee &+= 1
            render(input, output)
        }), ok("start", AudioDeviceStart(aggregate, ioProc)) else { return nil }
    }

    /// True once this tap needs replacing: the app's processes or the output device changed, or
    /// macOS stopped delivering audio (it can after sleep). Call regularly.
    func isStale(for current: [AudioObjectID]) -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        if beats.pointee != lastBeats { lastBeats = beats.pointee; lastBeatAt = now }
        return current != objects || defaultOutputUID() != deviceUID || now - lastBeatAt > 2
    }

    deinit {
        if aggregate != kAudioObjectUnknown {
            if let ioProc {
                AudioDeviceStop(aggregate, ioProc)
                AudioDeviceDestroyIOProcID(aggregate, ioProc)
            }
            AudioHardwareDestroyAggregateDevice(aggregate)
        }
        if tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap) }
        beats.deallocate()
    }

    private func ok(_ step: String, _ status: OSStatus) -> Bool {
        if status != noErr { log.error("audio tap: \(step, privacy: .public) failed, \(status)") }
        return status == noErr
    }
}
