#!/bin/sh
# Builds the native helpers into <out_dir>; anything newer than its source is skipped.
set -eu
[ $# -eq 1 ] || { echo "usage: build.sh <out_dir>" >&2; exit 2; }
src=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"
out=$(cd "$1" && pwd)
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

fresh() { [ -e "$1" ] && [ "$1" -nt "$2" ]; }

# Each target is built in the stage and moved in last, so a failed build is never skipped later.
if ! fresh "$out/native_menu" "$src/native_menu.m"; then
  xcrun clang -fobjc-arc -Wall -Wextra -Werror -framework AppKit "$src/native_menu.m" -o "$stage/native_menu"
  mv "$stage/native_menu" "$out/native_menu"
fi

for tool in shortcut_card bar_images; do
  if ! fresh "$out/$tool" "$src/$tool.swift"; then
    xcrun swiftc -O "$src/$tool.swift" -o "$stage/$tool"
    mv "$stage/$tool" "$out/$tool"
  fi
done

menus="$out/SketchyBar Menus.app"
if ! fresh "$menus/Contents/MacOS/SketchyBarMenus" "$src/menus.m"; then
  app="$stage/SketchyBar Menus.app"
  mkdir -p "$app/Contents/MacOS"
  xcrun clang -fobjc-arc -Wall -Wextra -Werror -framework Cocoa -framework ApplicationServices \
    "$src/menus.m" -o "$app/Contents/MacOS/SketchyBarMenus"
  "$app/Contents/MacOS/SketchyBarMenus" --test-anchor
  cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.mac-setup.menus</string>
<key>CFBundleName</key><string>SketchyBar Menus</string>
<key>CFBundleExecutable</key><string>SketchyBarMenus</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
  codesign --force --sign - "$app" 2>/dev/null
  rm -rf "$menus"
  mv "$app" "$menus"
fi
