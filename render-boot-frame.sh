#!/bin/sh
# Redraws the boot frame (Caelestia's logo at rest + "Caelestia KDE") in the current
# colours. The lock screen starts from exactly this picture at boot, and the KWin
# effect holds it on screen while the lock screen loads.
dir="$(cd "$(dirname "$0")" && pwd)"
r=""
for c in "$dir/bin/qmlrender" /usr/lib/caelestia-session-flow/qmlrender; do
    [ -x "$c" ] && r="$c" && break
done
[ -n "$r" ] || exit 0
out="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-session-flow"
mkdir -p "$out"
# Nothing changed since the last frame? Then there is nothing to do.
scheme="$HOME/.local/state/caelestia/scheme.json"
if [ -s "$out/boot-frame.png" ] && [ "$out/boot-frame.png" -nt "$scheme" ] && [ "$out/boot-frame.png" -nt "$dir/boot/BootFrame.qml" ]; then
    exit 0
fi
tmp="$(mktemp -d)" || exit 1
trap 'rm -rf -- "$tmp"' EXIT
QML_XHR_ALLOW_FILE_READ=1 "$r" "$dir/boot/BootFrame.qml" 1920 1080 1 1 "$tmp" --home="$HOME" >/dev/null 2>&1 \
    && [ -s "$tmp/frame-0000.png" ] && mv -f "$tmp/frame-0000.png" "$out/boot-frame.png"
