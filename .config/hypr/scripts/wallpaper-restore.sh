#!/usr/bin/env bash
# Draw the wallpaper recorded by theme.py (set by the installer or the picker).
state="${XDG_STATE_HOME:-$HOME/.local/state}/43pr/state.json"

img="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("wallpaper",""))' "$state" 2>/dev/null)"
live="$(cat "$HOME/.cache/43pr/last-live" 2>/dev/null)"
[[ -f "$img" || -f "$live" ]] || exit 0

# Wait for the awww daemon to be ready (up to ~5s)
for _ in {1..20}; do
    awww query >/dev/null 2>&1 && break
    sleep 0.25
done

# A live wallpaper was active: start it again through commands.sh
if [[ -f "$live" ]]; then
    dir="$HOME/.config/quickshell/modules/wallpapers"
    resize="$(jq -r '.resize // "fill"' "$dir/settings.json" 2>/dev/null)"
    exec bash "$dir/commands.sh" "$live" none 0 notheme "$resize"
fi

awww img "$img" -t none
