#!/usr/bin/env bash
# Usage: reactive.sh start|stop|auto
dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
qml="$dir/reactive.qml"
log="$HOME/.cache/43pr/reactive.log"
mkdir -p "$(dirname "$log")"

stop() {
    quickshell kill -p "$qml" 2>/dev/null
    pkill -f 'quickshell-reactive-cava.conf' 2>/dev/null
    sleep 0.2
}

start() {
    stop
    command -v cava >/dev/null || { echo "reactive.sh: cava is not installed" >>"$log"; exit 1; }
    setsid -f quickshell -p "$qml" >>"$log" 2>&1
}

case "$1" in
    start) start ;;
    stop)  stop ;;
    auto)  # for compositor autostart: only starts if enabled in settings
        [[ "$(jq -r '.reactiveEnabled // false' "$dir/settings.json" 2>/dev/null)" == true ]] && start ;;
esac