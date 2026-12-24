import Foundation

/// Decides when music should be lowered. Lowers at once, and waits `hold` seconds
/// of no timeline audio before letting it back up, so scrubbing doesn't pump the volume.
struct DuckLogic {
    var hold: TimeInterval = 0.5
    private(set) var ducked = false
    private var lastActive: TimeInterval = -.infinity

    mutating func update(timelinePlaying: Bool, now: TimeInterval) -> Bool {
        if timelinePlaying {
            lastActive = now
            ducked = true
        } else if ducked, now - lastActive >= hold {
            ducked = false
        }
        return ducked
    }

    mutating func reset() { ducked = false; lastActive = -.infinity }
}
