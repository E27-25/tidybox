#!/bin/bash
# Builds TidyBox.app from the Swift package and signs it for this Mac (ad hoc).
#   scripts/bundle.sh            -> build/TidyBox.app and build/TidyBox.zip
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${TIDYBOX_VERSION:-0.1.0}"
APP="build/TidyBox.app"

swift build -c release --product TidyBox
BIN="$(swift build -c release --show-bin-path)/TidyBox"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/TidyBox"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>TidyBox</string>
    <key>CFBundleDisplayName</key><string>TidyBox</string>
    <key>CFBundleIdentifier</key><string>io.github.e27-25.tidybox</string>
    <key>CFBundleExecutable</key><string>TidyBox</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
    <key>NSHumanReadableCopyright</key><string>MIT License</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP"
(cd build && rm -f TidyBox.zip && ditto -c -k --keepParent TidyBox.app TidyBox.zip)
echo "Built $APP and build/TidyBox.zip"
