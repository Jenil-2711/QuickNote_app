#!/usr/bin/env bash
# Builds Cozy Quick-Note Desk as a real macOS app, plus a .dmg and a .zip you can share,
# and checks the files it made.
#
#   ./scripts/build_app.sh                 builds dist/ (.app, .dmg and .zip)
#   ./scripts/build_app.sh --install       ...and installs the app into /Applications and opens it
#   ./scripts/build_app.sh --arm64-only    Apple Silicon only (for when Intel support is dropped)
#
# By default the app is a universal binary (Apple Silicon and Intel) for macOS 13 or later.
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="Cozy Quick-Note Desk"
EXEC="CozyQuickNoteDesk"
VERSION="$(tr -d '[:space:]' < VERSION)"
APP="dist/$NAME.app"
DMG="dist/CozyQuickNoteDesk-$VERSION.dmg"
ZIP="dist/CozyQuickNoteDesk-$VERSION.zip"

INSTALL=false
ARCH_FLAGS=(--arch arm64 --arch x86_64)
ARCH_LABEL="Apple Silicon + Intel"
for argument in "$@"; do
  case "$argument" in
    --install)    INSTALL=true ;;
    --arm64-only) ARCH_FLAGS=(--arch arm64); ARCH_LABEL="Apple Silicon only" ;;
    *) echo "Unknown option: $argument"; echo "Options: --install, --arm64-only"; exit 1 ;;
  esac
done

echo "▸ Building $NAME $VERSION ($ARCH_LABEL)…"
swift build -c release "${ARCH_FLAGS[@]}"
BIN="$(swift build -c release "${ARCH_FLAGS[@]}" --show-bin-path)"

echo "▸ Assembling the app…"
rm -rf "dist"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/$EXEC" "$APP/Contents/MacOS/$EXEC"
# The builder notes for each file in which folder of this Mac it was. Nobody needs that to run the app; the names of
# the functions stay, so a crash report can still be read.
strip -S "$APP/Contents/MacOS/$EXEC" 2>&1 | grep -v "invalidate the code signature" || true

# images, textures and the room (SwiftPM puts them in a resource bundle)
BUNDLE="$APP/Contents/Resources/${EXEC}_${EXEC}.bundle"
cp -R "$BIN/${EXEC}_${EXEC}.bundle" "$BUNDLE"
if [[ ! -f "$BUNDLE/Info.plist" ]]; then
  cat > "$BUNDLE/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>dev.cozy.QuickNoteDesk.resources</string>
  <key>CFBundleName</key><string>${EXEC}_${EXEC}</string>
  <key>CFBundlePackageType</key><string>BNDL</string>
</dict></plist>
PLIST
fi

echo "▸ Making the app icon…"
ICONSET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" assets/AppIcon-1024.png --out "$ICONSET/icon_${size}x${size}.png" > /dev/null
  sips -z "$((size * 2))" "$((size * 2))" assets/AppIcon-1024.png --out "$ICONSET/icon_${size}x${size}@2x.png" > /dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleIdentifier</key><string>dev.cozy.QuickNoteDesk</string>
  <key>CFBundleExecutable</key><string>$EXEC</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHumanReadableCopyright</key><string>Copyright © 2026 Jenil Charadva. MIT License.</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# One signature over the whole app (the resource bundle is sealed inside it), ad hoc so it runs on Apple Silicon.
echo "▸ Signing…"
codesign --force --sign - "$APP" 2>&1 | grep -v "replacing existing signature" || true

echo "▸ Packing the disk image and zip…"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
# hdiutil's UDZO format opens on every supported macOS. It prints a deprecation notice that is hidden here.
hdiutil create -volname "$NAME" -srcfolder "$STAGE" -ov -format UDZO "$DMG" 2>&1 >/dev/null | grep -v "deprecated" || true
ditto -c -k --keepParent "$APP" "$ZIP"

echo "▸ Checking the files…"
if [[ -f "$DMG" ]] && hdiutil verify "$DMG" > /dev/null 2>&1; then
  echo "  ✓ disk image checksum valid"
else
  echo "  ✗ the disk image is missing or damaged"; exit 1
fi
if unzip -tq "$ZIP" > /dev/null 2>&1; then
  echo "  ✓ zip is intact"
else
  echo "  ✗ the zip is damaged"; exit 1
fi
echo "  ✓ built for: $(lipo -archs "$APP/Contents/MacOS/$EXEC")"
if LC_ALL=C grep -qF "$HOME/" "$APP/Contents/MacOS/$EXEC"; then
  echo "  ⚠︎ the app contains the name of your home folder"
else
  echo "  ✓ no folder names of this Mac inside"
fi
if codesign --verify --strict "$APP" 2>/dev/null; then
  echo "  ✓ signature valid"
else
  echo "  ✗ signature check failed"; exit 1
fi

if $INSTALL; then
  echo "▸ Installing into /Applications…"
  # The app keeps running when asked to quit politely (so the shortcut survives), so stop every
  # copy of it directly: the installed one, the dist one and a `swift run` one.
  pkill -f "/Contents/MacOS/${EXEC}\$" 2>/dev/null || true
  pkill -f "\.build/.*/${EXEC}\$" 2>/dev/null || true
  sleep 1
  rm -rf "/Applications/$NAME.app"
  cp -R "$APP" "/Applications/"
  # Signed with your own free certificate, if this Mac has one, macOS recognises the app after each update, and the
  # Keychain does not ask for your password again. Only this copy: a certificate contains the name of its owner,
  # so the disk image and the zip above stay without it.
  IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Apple Development/ && !found++ {print $2}' || true)"
  if [[ -n "$IDENTITY" ]]; then
    if codesign --force --sign "$IDENTITY" "/Applications/$NAME.app" > /dev/null 2>&1 \
       && codesign --verify --strict "/Applications/$NAME.app" 2>/dev/null; then
      echo "  ✓ signed for this Mac with your certificate"
    else
      echo "  ⚠︎ your certificate could not be used; the app works without it"
      rm -rf "/Applications/$NAME.app"
      cp -R "$APP" "/Applications/"
    fi
  fi
  xattr -dr com.apple.quarantine "/Applications/$NAME.app" 2>/dev/null || true
  # The disk image and zip already hold the app, so drop the extra copy (it would show up twice in Spotlight).
  rm -rf "$APP"
  open "/Applications/$NAME.app"
fi

echo ""
echo "Done:"
echo "  $DMG ($(du -h "$DMG" | cut -f1))"
echo "  $ZIP ($(du -h "$ZIP" | cut -f1))"
if $INSTALL; then
  echo "  Installed in /Applications. Find it in Launchpad or Spotlight."
else
  echo "  App: $APP"
  echo "  Run './scripts/build_app.sh --install' to put it in /Applications."
fi
