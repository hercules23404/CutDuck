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

/// The player volume that sounds like `level` (0...1) of the original. Spotify's loudness goes
/// with the cube of its volume (measured: 50 gives 12%, 75 gives 41%), so its curve is 3.
func playerVolume(original: Int, level: Float, curve: Float) -> Int {
    Int((Float(original) * pow(level, 1 / curve)).rounded())
}
