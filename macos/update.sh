#!/bin/bash
# 🔄 the update pipeline: build → quit old pet → install to /Applications → start new pet
# usage: ./update.sh
set -e
cd "$(dirname "$0")"

DEST="/Applications/DesktopPet.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

./build_app.sh                             # 1. fresh build

# safety: only ever replace our own app
if [ -d "$DEST" ]; then
    ID=$(defaults read "$DEST/Contents/Info" CFBundleIdentifier 2>/dev/null || echo "")
    if [ "$ID" != "local.desktoppet" ]; then
        echo "❌ $DEST isn't DesktopPet (id: $ID), not touching it"
        exit 1
    fi
fi

# 2. quit the running pet (politely, then firmly)
osascript -e 'tell application id "local.desktoppet" to quit' 2>/dev/null || true
sleep 1
pkill -x DesktopPet 2>/dev/null || true

# 3. install
rm -rf "$DEST"
ditto DesktopPet.app "$DEST"

# links (desktoppet://…) should open the installed copy, not the build folder one
"$LSREGISTER" -u "$PWD/DesktopPet.app" 2>/dev/null || true
"$LSREGISTER" -f "$DEST"

# 4. start it
open "$DEST"
echo "✅ installed $DEST (build $(defaults read "$DEST/Contents/Info" CFBundleVersion))"
