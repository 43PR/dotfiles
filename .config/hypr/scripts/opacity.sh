#!/bin/bash
# ~/.config/hypr/scripts/opacity.sh <percent>
# Called by the Quickshell launcher, e.g.:  opacity.sh 80
pct="${1//%/}"
[[ "$pct" =~ ^[0-9]+$ ]] && (( pct >= 10 && pct <= 100 )) || exit 1

if (( pct == 100 )); then opacity=1.0; else opacity=$(awk -v p="$pct" 'BEGIN{printf "%g", p/100}'); fi
alpha=$(printf '%02X' "$(awk -v p="$pct" 'BEGIN{printf "%d", p*255/100 + 0.5}')")

# Saved in state/, not in rules.lua (rules.lua loads this file)
state_dir="$HOME/.config/quickshell/state"
mkdir -p "$state_dir"
printf 'hl.window_rule({ match = { class = ".*" }, opacity = "%s override" })
' "$opacity" > "$state_dir/opacity.lua"

# Only needed while you still have rofi installed; safe to delete after the migration
[ -f ~/.config/rofi/colors.rasi ] && \
    sed -i -E "s/(bg:[[:space:]]*#[0-9A-Fa-f]{6})([0-9A-Fa-f]{2})?;/\1$alpha;/" ~/.config/rofi/colors.rasi

hyprctl reload

# "SYNC OPACITY SCRIPT" is OFF (Missing file/key means ON.)
if grep -qE '"qsOpacityFollow"[[:space:]]*:[[:space:]]*false' \
    "$HOME/.config/quickshell/state/performance.json" 2>/dev/null; then
    exit 0
fi

# Quickshell: change the running instance live (no restart, no Theme.qml edit).
# Theme saves the value to hub.json itself.
if ! qs ipc call theme setBgAlpha "$opacity" >/dev/null 2>&1; then
    state="$HOME/.config/quickshell/state/hub.json"
    mkdir -p "$(dirname "$state")"
    if command -v jq >/dev/null 2>&1; then
        tmp=$(mktemp)
        if [ -s "$state" ]; then
            jq --argjson a "$opacity" '.bgAlpha = $a' "$state" > "$tmp"
        else
            jq -n --argjson a "$opacity" '{bgAlpha: $a}' > "$tmp"
        fi && mv "$tmp" "$state" || rm -f "$tmp"
    else
        printf '{"bgAlpha": %s}\n' "$opacity" > "$state"
    fi
    setsid qs >/dev/null 2>&1 &
fi
