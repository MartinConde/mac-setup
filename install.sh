#!/bin/sh
# First-time setup on a new Mac. Safe to run again.
set -e
cd "$(dirname "$0")"
command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh" >&2; exit 1; }
xcode-select -p >/dev/null 2>&1 || { echo "Install the Xcode command line tools first: xcode-select --install" >&2; exit 1; }
brew bundle
[ -f profile.toml ] || { cp profiles/example.toml profile.toml; echo "Created profile.toml from the example. Edit it, then run ./setup apply."; }
open -g -a AeroSpace
brew services start sketchybar
./setup apply
cat <<'NOTE'

Finish by hand:
  1. System Settings > Privacy & Security > Accessibility: allow AeroSpace (and BetterTouchTool, if you use it).
  2. System Settings > Menu Bar: set "Automatically hide and show the menu bar" to Always.
  3. Optional apps, not installed by this script: BetterTouchTool, Thaw, Droppy.
NOTE
