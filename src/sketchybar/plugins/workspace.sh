#!/bin/sh
# AeroSpace monitor IDs and SketchyBar display IDs use different orderings.
# Query the AppKit index so workspace buttons follow their actual display.
AEROSPACE=/opt/homebrew/bin/aerospace
SKETCHYBAR=/opt/homebrew/bin/sketchybar
assignments="$($AEROSPACE list-workspaces --all --format '%{workspace}|%{monitor-appkit-nsscreen-screens-id}' 2>/dev/null)" || exit 0
visible="$($AEROSPACE list-workspaces --monitor all --visible 2>/dev/null)" || exit 0
focused="$($AEROSPACE list-workspaces --focused 2>/dev/null)" || exit 0
occupied="$($AEROSPACE list-workspaces --monitor all --empty no 2>/dev/null)" || exit 0
set --
seen_displays=","
# Workspaces that show only while occupied or visible.
when_used=" @@WHEN_USED@@ "
for sid in @@KEYS@@; do
  display=$(printf '%s\n' "$assignments" | /usr/bin/awk -F '|' -v sid="$sid" '$1 == sid {print $2; exit}')
  case "$display" in
    ''|*[!0-9]*) set -- "$@" --set "space.$sid" drawing=off; continue ;;
  esac
  drawing=on
  case "$when_used" in
    *" $sid "*)
      drawing=off
      case "
$occupied
$visible
" in *"
$sid
"*) drawing=on ;; esac
      ;;
  esac
  # Only the first visible workspace on each display gets the outer curve.
  curved=off
  if [ "$drawing" = on ]; then
    case "$seen_displays" in
      *",$display,"*) ;;
      *) curved=on; seen_displays="${seen_displays}${display}," ;;
    esac
  fi
  # Extend the leading highlight left while preserving its right edge and row spacing.
  left_padding=4
  label_right=10
  if [ "$curved" = on ]; then
    left_padding=-8
    label_right=22
  fi
  background=off
  color=0xffaab9af
  fill=0xff35463d
  highlight=dim
  case "
$visible
" in *"
$sid
"*) background=on; color=0xffe3ece1 ;; esac
  if [ "$sid" = "$focused" ]; then
    background=on
    color=0xff18251d
    fill=0xffb8d0bb
    highlight=active
  fi
  if [ "$curved" = on ]; then
    fill=0x00000000
    set -- "$@" --set "space.$sid" "background.image=$HOME/.config/sketchybar/assets/workspace-first-$sid-$highlight.png"
  fi
  set -- "$@" --set "space.$sid" "display=$display" "drawing=$drawing" \
    "padding_left=$left_padding" "label.padding_right=$label_right" \
    "background.color=$fill" "background.drawing=$background" "background.image.drawing=$curved" "label.color=$color" "icon.color=$color"
done
[ "$#" -eq 0 ] || "$SKETCHYBAR" --animate tanh 10 "$@"

@@CHAT_LAYOUT@@
