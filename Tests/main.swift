import Foundation
var failures = 0
func check(_ ok: Bool, _ what: String) { print(ok ? "ok   " : "FAIL ", what); if !ok { failures += 1 } }
var d = DuckLogic()
check(!d.update(timelinePlaying: false, now: 0), "idle: music untouched")
check(d.update(timelinePlaying: true, now: 1), "play: lowers at once")
check(d.update(timelinePlaying: false, now: 1.3), "short gap: stays low")
check(d.update(timelinePlaying: true, now: 1.4), "play again: stays low")
check(d.update(timelinePlaying: false, now: 1.8), "hold counts from the last sound")
check(!d.update(timelinePlaying: false, now: 1.95), "pause: comes back after the hold")
check(d.update(timelinePlaying: true, now: 2), "next play lowers again")
d.reset()
check(!d.update(timelinePlaying: false, now: 2.01), "switching off releases at once")
exit(failures == 0 ? 0 : 1)
