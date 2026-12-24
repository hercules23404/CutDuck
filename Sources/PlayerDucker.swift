import AppKit

/// Lowers Spotify or Apple Music with the player's own volume control. That happens before any
/// volume mixer app gets the sound. Tapping can't do that: a mixer plays its own copy, which
/// a tap on the player doesn't touch.
/// Events go straight to the running process, so the player is never launched by accident.
final class PlayerDucker {
    let bundleID: String
    private let curve: Float
    private let queue: DispatchQueue
    private let defaults = UserDefaults.standard
    private let lock = NSLock()
    private var generation = 0          // lock
    private var access = Access.unknown // lock
    private enum Access { case unknown, allowed, denied }

    init(bundleID: String, curve: Float) {
        self.bundleID = bundleID
        self.curve = curve
        queue = DispatchQueue(label: "cutduck." + bundleID)
    }

    /// Whether macOS lets CutDuck control this player. If not, its sound is tapped instead.
    var isAllowed: Bool { lock.withLock { access == .allowed } }
    var isDenied: Bool { lock.withLock { access == .denied } }
    var needsRestoring: Bool { original != nil }

    private static let volume = fourCC("pVol"), playerState = fourCC("pPlS"), playing = fourCC("kPSP")

    /// The volume to go back to. Kept on disk so it can be put back after a crash.
    private var original: Int? {
        get { defaults.object(forKey: "original." + bundleID) as? Int }
        set { defaults.set(newValue, forKey: "original." + bundleID) }
    }
    private var duckedTo: Int? {
        get { defaults.object(forKey: "duckedTo." + bundleID) as? Int }
        set { defaults.set(newValue, forKey: "duckedTo." + bundleID) }
    }

    /// Safe to call repeatedly. A newer call interrupts a fade that is still running.
    func update(ducked: Bool, level: Float) {
        lock.lock(); generation += 1; let mine = generation; lock.unlock()
        queue.async { self.apply(ducked, level, mine) }
    }

    /// For quitting: puts the volume back before returning.
    func restoreNow() {
        lock.lock(); generation += 1; lock.unlock()
        let done = DispatchSemaphore(value: 0)
        queue.async {
            if self.original != nil { self.release(fade: false, mine: nil) }
            done.signal()
        }
        _ = done.wait(timeout: .now() + 3)  // an unanswered permission prompt must not block quitting
    }

    private func isCurrent(_ mine: Int?) -> Bool {
        guard let mine else { return true }
        lock.lock(); defer { lock.unlock() }
        return mine == generation
    }

    private func apply(_ ducked: Bool, _ level: Float, _ mine: Int) {
        guard isCurrent(mine), pid != nil else { return }
        if !ducked {
            if original != nil { release(fade: true, mine: mine) }
            return
        }
        if original == nil {
            guard get(Self.playerState)?.enumCodeValue == Self.playing, let now = currentVolume(), now > 0 else { return }
            original = now
            duckedTo = now
            log.notice("\(self.bundleID, privacy: .public): lowering from \(now)")
        }
        guard let original else { return }
        fade(to: playerVolume(original: original, level: level, curve: curve), seconds: 0.2, mine: mine)
    }

    private func release(fade fading: Bool, mine: Int?) {
        guard let target = original, let now = currentVolume() else { return }
        // Moved by hand while lowered: that is the volume the user wants now.
        if let expected = duckedTo, abs(now - expected) > 3 {
            log.notice("\(self.bundleID, privacy: .public): volume was changed by hand, keeping \(now)")
            original = nil; duckedTo = nil
            return
        }
        if fading { fade(to: target, seconds: 0.6, mine: mine) }
        guard isCurrent(mine) else { return }
        setVolume(target)
        // Spotify can land one below what it was told; without this the volume would creep down.
        if let landed = currentVolume(), landed == target - 1, target < 100 { setVolume(target + 1) }
        log.notice("\(self.bundleID, privacy: .public): back to \(self.currentVolume() ?? -1), wanted \(target)")
        original = nil; duckedTo = nil
    }

    private func fade(to target: Int, seconds: Double, mine: Int?) {
        guard let start = duckedTo ?? currentVolume(), start != target else { return }
        let steps = min(abs(target - start), Int(seconds / 0.03))
        for step in 1...max(1, steps) {
            guard isCurrent(mine) else { return }
            setVolume(start + (target - start) * step / max(1, steps))
            Thread.sleep(forTimeInterval: seconds / Double(max(1, steps)))
        }
    }

    // MARK: Apple events

    private var pid: pid_t? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.processIdentifier
    }

    private func currentVolume() -> Int? { get(Self.volume).map { Int($0.int32Value) } }

    private func setVolume(_ value: Int) {
        guard let event = event("setd", Self.volume) else { return }
        event.setParam(NSAppleEventDescriptor(int32: Int32(value)), forKeyword: Self.fourCC("data"))
        if send(event) != nil { duckedTo = value }
    }

    private func get(_ property: OSType) -> NSAppleEventDescriptor? {
        event("getd", property).flatMap(send)?.paramDescriptor(forKeyword: keyDirectObject)
    }

    private func event(_ verb: String, _ property: OSType) -> NSAppleEventDescriptor? {
        guard let pid else { return nil }
        let event = NSAppleEventDescriptor(eventClass: Self.fourCC("core"), eventID: Self.fourCC(verb),
                                           targetDescriptor: NSAppleEventDescriptor(processIdentifier: pid),
                                           returnID: AEReturnID(kAutoGenerateReturnID),
                                           transactionID: AETransactionID(kAnyTransactionID))
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(NSAppleEventDescriptor(typeCode: Self.fourCC("prop")), forKeyword: Self.fourCC("want"))
        record.setDescriptor(NSAppleEventDescriptor(enumCode: Self.fourCC("prop")), forKeyword: Self.fourCC("form"))
        record.setDescriptor(NSAppleEventDescriptor(typeCode: property), forKeyword: Self.fourCC("seld"))
        record.setDescriptor(NSAppleEventDescriptor.null(), forKeyword: Self.fourCC("from"))
        guard let specifier = record.coerce(toDescriptorType: Self.fourCC("obj ")) else { return nil }
        event.setParam(specifier, forKeyword: keyDirectObject)
        return event
    }

    private func send(_ event: NSAppleEventDescriptor) -> NSAppleEventDescriptor? {
        do {
            // Long enough for the first-time permission prompt to be answered.
            let reply = try event.sendEvent(options: [.waitForReply], timeout: 60)
            lock.withLock { access = .allowed }
            return reply
        } catch {
            if (error as NSError).code == Int(errAEEventNotPermitted) { lock.withLock { access = .denied } }
            log.error("\(self.bundleID, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private static func fourCC(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }

    /// Asks for permission once the player is open, up front instead of mid-edit.
    func prepare() {
        queue.async { if self.lock.withLock({ self.access == .unknown }), self.pid != nil { _ = self.currentVolume() } }
    }
}
