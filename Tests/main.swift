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
check(playerVolume(original: 100, level: 0.1, curve: 3) == 46, "Spotify: a tenth as loud is volume 46")
check(playerVolume(original: 50, level: 0.1, curve: 3) == 23, "Spotify: lowering is relative to your volume")
check(playerVolume(original: 80, level: 0, curve: 3) == 0, "silent is silent")
check(playerVolume(original: 80, level: 0.1, curve: 1) == 8, "linear player")
exit(failures == 0 ? 0 : 1)
