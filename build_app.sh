#!/bin/bash
# Builds Groove.app (needed so macOS can ask for Spotify/Music Automation permission properly).
set -e
cd "$(dirname "$0")"
mkdir -p .build/release
# Compile directly with swiftc (avoids SwiftPM, which can break on mismatched Command Line Tools).
OPT="${OPT:--Onone}"
if [ "$UNIVERSAL" = "1" ]; then
  # Build for both Intel and Apple silicon, then merge into one binary.
  swiftc $OPT -target x86_64-apple-macos14.0 Sources/Groove/*.swift -o .build/release/Groove-x86
  swiftc $OPT -target arm64-apple-macos14.0 Sources/Groove/*.swift -o .build/release/Groove-arm
  lipo -create .build/release/Groove-x86 .build/release/Groove-arm -output .build/release/Groove
else
  swiftc $OPT Sources/Groove/*.swift -o .build/release/Groove
fi
APP=Groove.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
cp .build/release/Groove "$APP/Contents/MacOS/Groove"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Groove</string>
  <key>CFBundleIdentifier</key><string>com.example.groove</string>
  <key>CFBundleExecutable</key><string>Groove</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Groove reads the current song from Spotify and Music.</string>
</dict></plist>
PL
codesign --force --sign - "$APP"
echo "Built $APP. Run:  open $APP"
