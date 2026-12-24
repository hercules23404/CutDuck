#!/bin/zsh
# Tests, builds, signs and installs CutDuck.app into ~/Applications.
set -e
cd "$(dirname "$0")"
mkdir -p build
swiftc Sources/DuckLogic.swift Tests/main.swift -o build/tests && build/tests
app=build/CutDuck.app
rm -rf "$app"; mkdir -p "$app/Contents/MacOS"
cat > "$app/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>CutDuck</string>
<key>CFBundleIdentifier</key><string>local.cutduck</string>
<key>CFBundleName</key><string>CutDuck</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.4</string>
<key>LSUIElement</key><true/>
<key>NSAppleEventsUsageDescription</key><string>CutDuck turns Spotify down while your CapCut timeline plays, then back up.</string>
<key>NSAudioCaptureUsageDescription</key><string>CutDuck listens for your CapCut timeline playing and turns Dia's sound down. Nothing is recorded or saved.</string>
</dict></plist>
P
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macosx14.4" Sources/*.swift -o "$app/Contents/MacOS/CutDuck"
# A stable signature keeps the permissions you granted after a rebuild.
identity=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')
codesign --force --sign "${identity:--}" "$app"
mkdir -p ~/Applications
pkill -TERM -x CutDuck && sleep 1 || true
rm -rf ~/Applications/CutDuck.app
cp -R "$app" ~/Applications/
echo "Installed ~/Applications/CutDuck.app"
