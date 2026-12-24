#!/bin/zsh
# ./build.sh            test, build for this Mac and install into ~/Applications
# ./build.sh --package  test and build the public download, build/CutDuck.zip (installs nothing)
set -euo pipefail
cd "$(dirname "$0")"
version=1.2.1
package=false
case "${1:-}" in
  "") ;;
  --package) package=true ;;
  --version) echo $version; exit ;;
  *) echo "usage: ./build.sh [--package | --version]" >&2; exit 2 ;;
esac

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "CutDuck needs Apple's free command line tools. Run: xcode-select --install" >&2
  exit 1
fi

mkdir -p build
swiftc Sources/DuckLogic.swift Sources/MusicApps.swift Tests/main.swift -o build/tests
build/tests

app=build/CutDuck.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp LICENSE "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>CutDuck</string>
<key>CFBundleIdentifier</key><string>local.cutduck</string>
<key>CFBundleName</key><string>CutDuck</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$version</string>
<key>LSMinimumSystemVersion</key><string>14.4</string>
<key>LSUIElement</key><true/>
<key>NSAppleEventsUsageDescription</key><string>CutDuck turns your music player down while your CapCut timeline plays, then back up.</string>
<key>NSAudioCaptureUsageDescription</key><string>CutDuck listens for your CapCut timeline playing and turns your music down. Nothing is recorded or saved.</string>
</dict></plist>
P

if $package; then archs=(arm64 x86_64); else archs=($(uname -m)); fi
binaries=()
for arch in $archs; do
  swiftc -O -swift-version 5 -target "$arch-apple-macosx14.4" Sources/*.swift -o "build/CutDuck-$arch"
  binaries+=("build/CutDuck-$arch")
done
lipo -create $binaries -output "$app/Contents/MacOS/CutDuck"

# The hardened runtime stops other software from injecting code into CutDuck and using its
# audio permission. Controlling music players needs an explicit entitlement under it.
if $package; then
  # Signed without an identity: a developer certificate would put its owner's email in the app.
  codesign --force --options runtime --entitlements CutDuck.entitlements --sign - "$app"
  codesign --verify --strict "$app"
  rm -f build/CutDuck.zip
  ditto -c -k --keepParent "$app" build/CutDuck.zip
  echo "Built build/CutDuck.zip, version $version"
else
  # Your own certificate, if you have one, keeps the audio permission after a rebuild.
  identity=$(security find-identity -v -p codesigning | awk '/Apple Development/{print $2; exit}')
  codesign --force --options runtime --entitlements CutDuck.entitlements --sign "${identity:--}" "$app"
  mkdir -p ~/Applications
  if pkill -TERM -x CutDuck; then sleep 1; fi
  rm -rf ~/Applications/CutDuck.app
  cp -R "$app" ~/Applications/
  echo "Installed ~/Applications/CutDuck.app"
fi
