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

func music(_ id: String, _ name: String, _ category: String? = nil) -> Bool { MusicApps.matches(bundleID: id, name: name, category: category) }
check(music("com.google.Chrome", "Google Chrome"), "Chrome is lowered")
check(music("com.apple.Safari", "Safari"), "Safari is lowered")
check(music("com.operasoftware.Opera", "Opera"), "Opera is lowered")
check(music("company.thebrowser.dia", "Dia"), "Dia is lowered")
check(music("com.example.player", "Some Player", "public.app-category.music"), "any declared music app is lowered")
check(music("com.example.tidal", "TIDAL"), "known players are lowered by name")
check(!music("com.lemon.lvoverseas", "CapCut", "public.app-category.video"), "CapCut is never lowered")
check(!music("net.whatsapp.WhatsApp", "WhatsApp", "public.app-category.social-networking"), "calls are left alone")
exit(failures == 0 ? 0 : 1)
