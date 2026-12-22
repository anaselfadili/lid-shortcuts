#!/bin/zsh
# Builds "Lid Shortcuts.app" next to this script, for Apple chips and Intel. Needs Xcode 26 or newer.
set -e
cd "${0:A:h}"
APP="Lid Shortcuts.app"
VERSION=$(<VERSION)
MACOS=14.2                                       # oldest macOS the app opens on
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

compile() {                                      # one chip type
  local target="$1-apple-macosx$MACOS"
  clang -Wall -O2 -target $target -c Sources/Hardware.c -o "$TMP/$1.o"
  swiftc -O -target $target -import-objc-header Sources/Hardware.h Sources/*.swift "$TMP/$1.o" -o "$TMP/$1"
}
compile arm64 & ARM=$!
compile x86_64 & INTEL=$!
xcrun actool Icon/AppIcon.icon --compile "$APP/Contents/Resources" --app-icon AppIcon --platform macosx \
  --minimum-deployment-target $MACOS --output-partial-info-plist "$TMP/icon.plist" >/dev/null & ICON=$!
wait $ARM; wait $INTEL; wait $ICON
lipo -create "$TMP/arm64" "$TMP/x86_64" -output "$APP/Contents/MacOS/LidShortcuts"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>LidShortcuts</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleIconName</key><string>AppIcon</string>
<key>CFBundleIdentifier</key><string>io.github.anaselfadili.lid-shortcuts</string>
<key>CFBundleName</key><string>Lid Shortcuts</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>LSMinimumSystemVersion</key><string>$MACOS</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP $VERSION"
