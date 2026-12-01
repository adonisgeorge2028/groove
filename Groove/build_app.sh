#!/bin/bash
# Builds Groove.app. Compiles with swiftc directly (avoids SwiftPM problems on mismatched Command Line Tools).
set -e
cd "$(dirname "$0")"
mkdir -p .build/release
OPT="${OPT:--Onone}"
FLAGS="$OPT -swift-version 5"
if [ "$UNIVERSAL" = "1" ]; then
  # Build for both Intel and Apple silicon, then merge into one binary.
  swiftc $FLAGS -target x86_64-apple-macos14.0 Sources/Groove/*.swift -o .build/release/Groove-x86
  swiftc $FLAGS -target arm64-apple-macos14.0 Sources/Groove/*.swift -o .build/release/Groove-arm
  lipo -create .build/release/Groove-x86 .build/release/Groove-arm -output .build/release/Groove
else
  swiftc $FLAGS Sources/Groove/*.swift -o .build/release/Groove
fi

APP=Groove.app
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Groove "$APP/Contents/MacOS/Groove"

# App icon: build AppIcon.icns from Icon/icon_1024.png (sips and iconutil ship with macOS)
if [ -f Icon/icon_1024.png ]; then
  rm -rf .build/Groove.iconset; mkdir -p .build/Groove.iconset
  for s in 16 32 128 256 512; do
    sips -z $s $s Icon/icon_1024.png --out ".build/Groove.iconset/icon_${s}x${s}.png" >/dev/null
    d=$((s*2))
    sips -z $d $d Icon/icon_1024.png --out ".build/Groove.iconset/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns .build/Groove.iconset -o "$APP/Contents/Resources/AppIcon.icns"
fi

cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Groove</string>
  <key>CFBundleDisplayName</key><string>Groove</string>
  <key>CFBundleIdentifier</key><string>com.example.groove</string>
  <key>CFBundleExecutable</key><string>Groove</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.3</string>
  <key>CFBundleVersion</key><string>3</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Groove reads the current song from Spotify and Music.</string>
  <key>NSScreenCaptureUsageDescription</key><string>Groove listens to your Mac's audio (in memory only) to pulse lights with the beat.</string>
</dict></plist>
PL
codesign --force --sign - "$APP"
echo "Built $APP. Run:  open $APP"
