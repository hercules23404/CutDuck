# CutDuck

A small macOS menu bar app that turns your music down while your CapCut timeline
plays, and back up when you pause.

It lowers **Spotify** and the **Dia** browser.

## Install

You need macOS 14.4 or later and Xcode (or its command line tools).

```bash
git clone https://github.com/hercules23404/CutDuck.git
cd CutDuck
./build.sh
open ~/Applications/CutDuck.app
```

macOS asks for two permissions the first time:

- **Control Spotify**, to change its volume.
- **System audio recording**, to hear when CapCut is playing and to turn Dia down.
  Nothing is recorded, saved or sent anywhere.

## Use

Click the music note in the menu bar to switch CutDuck on or off, choose how low the
music goes, or open it at login.

## How it works

- **Noticing playback:** CapCut keeps its audio output open even while paused, so CutDuck
  measures the sound CapCut makes, using a Core Audio process tap. Sound lowers the music at
  once. Half a second without sound brings it back.
- **Spotify:** its own volume is changed with Apple events. The original volume is
  saved to disk, so it can be restored after a crash.
- **Dia:** it has no volume control, so while the timeline plays CutDuck taps its audio
  and plays it back quieter. The rest of the time Dia's audio is untouched.

## Good to know

- Half a second of total silence in your timeline counts as a pause.
- Any sound from CapCut lowers the music, including clip previews.
- Everything playing in Dia is lowered, not only music.
- If CutDuck crashes while the music is low, Spotify stays quiet until you reopen it.
- macOS has no public way to check the audio permission, so CutDuck uses a private
  system call for that. A future macOS version could break it.
- Without an Apple Development certificate the app is signed ad hoc, and macOS may ask
  for the permissions again after each rebuild.

## Other apps

App names are matched by their `.app` name. To follow a different editor, change
`"CapCut"` in `Sources/TimelineMeter.swift`. To lower a different browser, change `"Dia"` in
`Sources/DiaDucker.swift`.

Not affiliated with CapCut, Spotify or The Browser Company.

## License

[MIT](LICENSE)
