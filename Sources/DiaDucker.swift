import AudioToolbox
import CoreAudio
import Foundation

/// Values shared with the realtime audio callback. Plain memory: no locks or allocation there.
struct GainState {
    var gain: Float = 1
    var target: Float = 1
    var downStep: Float = 0
    var upStep: Float = 0
    var peakIn: Float = 0
    var peakOut: Float = 0
}

/// Lowers Dia by taking over its sound while the timeline plays and replaying it quieter.
/// Nothing is recorded, and Dia's audio is untouched the rest of the time.
final class DiaDucker {
    private let state = UnsafeMutablePointer<GainState>.allocate(capacity: 1)
    private var tap: ProcessTap?
    private var retryAfter: TimeInterval = 0

    init() { state.initialize(to: GainState()) }

    /// Called on every tick, so it also follows new Dia processes and output device changes.
    func update(ducked: Bool, level: Float, processes: AudioProcesses) {
        if !ducked {
            guard let tap else { return }
            state.pointee.target = 1
            if state.pointee.gain >= 0.999 || tap.isStale(for: tap.objects) { stop() }
            return
        }
        state.pointee.target = level
        let objects = processes.objects(of: "Dia")
        if let tap {
            if objects.isEmpty { stop(); return }
            if !tap.isStale(for: objects) { return }
            stop()  // rebuild, still lowered
            state.pointee.gain = level
            start(objects)
        } else if processes.isPlaying("Dia"), ProcessInfo.processInfo.systemUptime > retryAfter,
                  AudioPermission.isGranted {
            state.pointee.gain = 1
            start(objects)
        }
    }

    private func start(_ objects: [AudioObjectID]) {
        let state = self.state
        state.pointee.peakIn = 0
        state.pointee.peakOut = 0
        tap = ProcessTap(objects, mute: .mutedWhenTapped, prepare: { rate in
            state.pointee.downStep = Float(1 / (0.2 * rate))
            state.pointee.upStep = Float(1 / (0.6 * rate))
        }, render: { input, output in render(state, input, output) })
        if tap == nil {
            retryAfter = ProcessInfo.processInfo.systemUptime + 3
        } else {
            log.notice("dia: lowering")
        }
    }

    func stop() {
        guard tap != nil else { return }
        tap = nil
        let s = state.pointee
        log.notice("dia: released, peak in \(s.peakIn), last peak out \(s.peakOut), gain \(s.gain)")
    }
}

/// Runs on the realtime audio thread.
private func render(_ state: UnsafeMutablePointer<GainState>,
                    _ input: UnsafePointer<AudioBufferList>, _ output: UnsafeMutablePointer<AudioBufferList>) {
    let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
    let outputs = UnsafeMutableAudioBufferListPointer(output)
    for buffer in outputs { if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) } }
    // An output device's own microphone comes first; the tap is always the last input.
    guard inputs.count > 0, outputs.count > 0 else { return }
    let source = inputs[inputs.count - 1]
    guard let sourceData = source.mData?.assumingMemoryBound(to: Float.self),
          let left = outputs[0].mData?.assumingMemoryBound(to: Float.self) else { return }
    let inChannels = Int(source.mNumberChannels), outChannels = Int(outputs[0].mNumberChannels)
    guard inChannels > 0, outChannels > 0 else { return }
    let frames = min(Int(source.mDataByteSize) / 4 / inChannels, Int(outputs[0].mDataByteSize) / 4 / outChannels)
    // Second channel: interleaved in the first buffer, or in a buffer of its own.
    var right: UnsafeMutablePointer<Float>?
    var rightStride = outChannels
    if outChannels > 1 {
        right = left + 1
    } else if outputs.count > 1 {
        right = outputs[1].mData?.assumingMemoryBound(to: Float.self)
        rightStride = max(1, Int(outputs[1].mNumberChannels))
    }

    var gain = state.pointee.gain
    let target = state.pointee.target, down = state.pointee.downStep, up = state.pointee.upStep
    var peakIn: Float = 0, peakOut: Float = 0
    for frame in 0..<frames {
        if gain > target { gain = max(target, gain - down) } else if gain < target { gain = min(target, gain + up) }
        let l = sourceData[frame * inChannels]
        let r = inChannels > 1 ? sourceData[frame * inChannels + 1] : l
        if let right {
            left[frame * outChannels] = l * gain
            right[frame * rightStride] = r * gain
        } else {
            left[frame * outChannels] = (l + r) * 0.5 * gain
        }
        peakIn = max(peakIn, abs(l))
        peakOut = max(peakOut, abs(l * gain))
    }
    state.pointee.gain = gain
    state.pointee.peakIn = max(state.pointee.peakIn, peakIn)
    state.pointee.peakOut = peakOut
}
