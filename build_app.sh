#!/bin/bash
# 🔨 builds DesktopPet.app (double-clickable)
# to build AND install the update into /Applications, use ./update.sh
set -e
cd "$(dirname "$0")"

VERSION="0.2"                              # bump for big changes
BUILD=$(date +%Y.%m.%d.%H%M)               # every build gets a new number

swift build -c release                     # compile

APP="DesktopPet.app"
rm -rf "$APP"                              # fresh copy
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/DesktopPet "$APP/Contents/MacOS/"

# 🐹🐙 copy sprite frames (PNGs only, not the big source sheets)
rsync -am --exclude='*_old/' --include='*/' --include='*.png' --exclude='*' Sprites/ "$APP/Contents/Resources/Sprites/"

# 🎨 icon (remake with: swift tools/make_icon.swift && iconutil -c icns Assets/AppIcon.iconset -o Assets/AppIcon.icns)
cp Assets/AppIcon.icns "$APP/Contents/Resources/"

# app info (LSUIElement = no Dock icon)
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>DesktopPet</string>
    <key>CFBundleDisplayName</key><string>DesktopPet</string>
    <key>CFBundleExecutable</key><string>DesktopPet</string>
    <key>CFBundleIdentifier</key><string>local.desktoppet</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleVersion</key><string>$BUILD</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key><string>local.desktoppet</string>
            <key>CFBundleURLSchemes</key><array><string>desktoppet</string></array>
        </dict>
    </array>
</dict>
</plist>
EOF

codesign --force --sign - "$APP"           # local signature so macOS runs it

echo "✅ built $APP v$VERSION (build $BUILD)"
