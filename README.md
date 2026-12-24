# CutDuck

A small macOS menu bar app that turns your music down while your CapCut timeline
plays, and back up when you pause.

It lowers:

- **Music apps:** Spotify, Apple Music and any other app that tells macOS it is a music app,
  plus a list of well-known players that may not.
- **Browsers:** Chrome, Safari, Opera and Dia.

Everything else, such as calls and notifications, is left alone.

## Install

CutDuck is free and needs macOS 14.4 or later, on Apple silicon or Intel.

### Download

1. Get **CutDuck.zip** from the [latest release](https://github.com/hercules23404/CutDuck/releases/latest),
   unzip it and move CutDuck to your Applications folder.
2. Open it. macOS will say it can't verify the app, because CutDuck isn't registered with
   Apple's paid developer program. Click **Done**.
3. Go to **System Settings > Privacy & Security**, scroll down and click **Open Anyway**.

You only do this once per version. To check your download first, see [SECURITY.md](SECURITY.md).

### Or build it yourself

This avoids the warning and takes about a minute. It needs Apple's free command line tools
(`xcode-select --install`).

```bash
git clone https://github.com/hercules23404/CutDuck.git
cd CutDuck
./build.sh
open ~/Applications/CutDuck.app
```

### First run

macOS asks for one permission the first time, **system audio recording**. CutDuck needs it to
hear when CapCut is playing and to turn the music down. Nothing is recorded, saved or sent
anywhere.

## Use

Click the music note in the menu bar to switch CutDuck on or off, choose how low the
music goes, or open it at login.

## How it works

- **Noticing playback:** CapCut keeps its audio output open even while paused, so CutDuck
  measures the sound CapCut makes, using a Core Audio process tap. Sound lowers the music at
  once. Half a second without sound brings it back.
- **Lowering the music:** while the timeline plays, CutDuck taps the sound of the music apps
  and plays it back quieter. The rest of the time their sound is untouched, and if CutDuck
  quits or crashes macOS gives them their normal sound back.
- **Finding the right apps:** sound is traced to the app that owns it, including browser
  helper processes. Safari's helper is shared with other apps, so macOS is asked whom it
  is working for.

## Good to know

- Half a second of total silence in your timeline counts as a pause.
- Any sound from CapCut lowers the music, including clip previews.
- Everything playing in those browsers is lowered, including video calls in a tab.
- Music-making apps such as GarageBand may count as music apps too.
- macOS has no public way to check the audio permission, or to trace Safari's
  sound, so CutDuck uses private system calls for both. A future macOS version could break them.
- macOS may ask for the audio permission again after you update.

## Uninstall

Quit CutDuck from its menu and move it to the Trash. If you turned on "Open at login", turn
it off first.

## Contributing and security

See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).

## Other apps

To lower another app, add it to `Sources/MusicApps.swift`. To follow a different editor,
change `"CapCut"` in `Sources/AudioProcesses.swift`.

Not affiliated with CapCut or any of the apps it lowers.

## License

[MIT](LICENSE)
