#!/usr/bin/env bash
# Called by the Beeper rule in aerospace.toml whenever a Beeper window is detected.
# Beeper's popups (shortcut hints, emoji reactions, ...) are windows with the same app id and the
# same title as the main window, so they can't be told apart by title. The main window is the
# one with the lowest window id (it is created first): tile it, float all the others.
AEROSPACE=/opt/homebrew/bin/aerospace
BUNDLE=com.automattic.beeper.desktop

sleep 0.3   # let AeroSpace finish registering the new window

wins=$("$AEROSPACE" list-windows --monitor all --app-bundle-id "$BUNDLE" --format '%{window-id} %{window-layout}' 2>/dev/null | sort -n)
main=$(echo "$wins" | awk 'NR==1{print $1}')

echo "$wins" | while read -r id layout; do
  [ -n "$id" ] || continue
  if [ "$id" = "$main" ]; then want=tiling; else want=floating; fi
  case "$layout:$want" in
    floating:floating) ;;
    floating:tiling) "$AEROSPACE" layout --window-id "$id" tiling ;;
    *:floating) "$AEROSPACE" layout --window-id "$id" floating ;;
    *:tiling) ;;   # already tiled (h_tiles / v_tiles / ...)
  esac
done
