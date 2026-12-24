import CoreAudio
import Foundation

/// Tells whether CapCut is making sound. CapCut keeps its audio output running even while
/// paused, so "is it using audio" is always yes. The sound itself is what stops on pause.
final class TimelineMeter {
    /// About -90 dB: far below any recording's background noise, above digital silence.
    private static let threshold: Float = 0.00003
    private let peak = UnsafeMutablePointer<Float>.allocate(capacity: 1)
    private var tap: ProcessTap?
    private var retryAfter: TimeInterval = 0

    init() { peak.initialize(to: 0) }

    /// Sound since the last call. Only listens while CapCut has its audio output open.
    func isSounding(_ processes: AudioProcesses) -> Bool {
        let objects = processes.objects(of: "CapCut")
        guard !objects.isEmpty, processes.isPlaying("CapCut"), AudioPermission.isGranted else { stop(); return false }
        if let tap, tap.isStale(for: objects) { stop() }
        let now = ProcessInfo.processInfo.systemUptime
        if tap == nil, now > retryAfter {
            let peak = self.peak
            tap = ProcessTap(objects, mute: .unmuted) { input, output in
                for buffer in UnsafeMutableAudioBufferListPointer(output) {
                    if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
                }
                let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
                guard let last = inputs.last, let samples = last.mData?.assumingMemoryBound(to: Float.self) else { return }
                var loudest = peak.pointee
                for i in 0..<Int(last.mDataByteSize) / 4 { loudest = max(loudest, abs(samples[i])) }
                peak.pointee = loudest
            }
            log.notice("capcut: \(self.tap == nil ? "could not listen" : "listening", privacy: .public)")
            if tap == nil { retryAfter = now + 3 }
        }
        let level = peak.pointee
        peak.pointee = 0
        return level > Self.threshold
    }

    func stop() { tap = nil; peak.pointee = 0 }
}
