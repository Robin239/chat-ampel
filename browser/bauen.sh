#!/bin/sh
# Baut Browser.app neben dieser Datei. Aufruf: sh bauen.sh
set -e
cd "$(dirname "$0")"
mkdir -p Browser.app/Contents/MacOS
swiftc -O main.swift -o Browser.app/Contents/MacOS/Browser
cat > Browser.app/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.robin239.chat-ampel.browser</string>
<key>CFBundleName</key><string>Browser</string>
<key>CFBundleExecutable</key><string>Browser</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
codesign --force -s - Browser.app
echo fertig
