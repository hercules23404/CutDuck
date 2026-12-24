# Contributing

Bug reports and pull requests are welcome.

- `./build.sh` runs the tests, then builds and installs the app.
- To add an app to lower, edit `Sources/MusicApps.swift` and add a check in `Tests/main.swift`.
- Try your change with sound playing. The tests cover the decisions, not the audio.
- Please keep it free of dependencies and networking.

To release: change `version` in `build.sh`, merge, then push a matching tag such as `v1.2`.
