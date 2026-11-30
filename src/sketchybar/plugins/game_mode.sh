#!/bin/sh
# Game mode: the game workspace keeps the external display and the others move to the MacBook.
# Force-assigned workspaces cannot be moved by command, so this rewrites their assignment and reloads.
# Usage: game_mode.sh [on|off]   (no argument toggles)
AEROSPACE=/opt/homebrew/bin/aerospace
SKETCHYBAR=/opt/homebrew/bin/sketchybar
CONFIG="$HOME/.aerospace.toml"
MARK='# game mode: MacBook'
EXTERNAL="@@EXTERNAL@@"
BUILTIN="@@BUILTIN@@"

if grep -q "^@@MARKED@@ = \['built-in" "$CONFIG"; then current=on; else current=off; fi
target="${1:-toggle}"
[ "$target" = toggle ] && { [ "$current" = on ] && target=off || target=on; }

case "$target" in
  on)
    pattern=$BUILTIN
    next=@@GAME@@
    # Hide the bar on the external display so the game gets the full screen.
    bar=$($AEROSPACE list-monitors --format '%{monitor-name}|%{monitor-appkit-nsscreen-screens-id}' |
      /usr/bin/awk -F '|' 'tolower($1) ~ /built-in|color lcd/ {print $2; exit}')
    ;;
  off) pattern=$EXTERNAL; next=@@FIRST@@; bar=all ;;
  *) echo "usage: $0 [on|off]" >&2; exit 2 ;;
esac

mac=$($AEROSPACE list-workspaces --monitor all --visible --format '%{workspace}|%{monitor-name}' |
  /usr/bin/awk -F '|' 'tolower($2) ~ /built-in|color lcd/ {print $1; exit}')
if [ "$target" != "$current" ]; then
  /usr/bin/sed -i '' "s@= \[.*\]\(  $MARK\)\$@= $pattern\1@" "$CONFIG"
  $AEROSPACE reload-config --no-gui || exit 1
fi
# Reload does not re-home visible workspaces; switching to them does.
# Leaving game mode: show a MacBook workspace there first, so the switch back is not a no-op.
if [ "$target" = off ]; then
  case "$mac" in @@BUILTIN_KEYS@@) ;; *) mac=@@BUILTIN_FIRST@@ ;; esac
  $AEROSPACE workspace "$mac"
fi
$AEROSPACE workspace "$next"
$SKETCHYBAR --bar display="${bar:-all}" --trigger aerospace_workspace_change
