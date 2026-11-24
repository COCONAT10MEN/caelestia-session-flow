#!/bin/sh
# Renders the boot splash pictures into ~/.cache/caelestia-session-flow/plymouth/:
#   logo.png   shutdown/reboot: Caelestia's logo at rest, centred, in your current colours
#   ghost.png  boot: the logo as a faint hollow outline (fixed neutral colour); the KWin
#              effect and the lock screen show the very same one after it
# Run as your user; the sudo install step copies them into the Plymouth theme.
set -e
dir="$(cd "$(dirname "$0")/.." && pwd)"
r=""
for c in "$dir/bin/qmlrender" "$dir/tools/qmlrender/build/qmlrender" /usr/lib/caelestia-session-flow/qmlrender; do
    [ -x "$c" ] && r="$c" && break
done
[ -n "$r" ] || { echo "qmlrender not found" >&2; exit 1; }
out="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-session-flow/plymouth"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/logo" "$tmp/ghost" "$out"
QML_XHR_ALLOW_FILE_READ=1 "$r" "$dir/boot/BootFrame.qml" 1920 1080 1 1 "$tmp/logo" --home="$HOME" >/dev/null 2>&1
QML_XHR_ALLOW_FILE_READ=1 "$r" "$dir/boot/BootFrame.qml" 1920 1080 1 1 "$tmp/ghost" --home="$HOME" --ghost >/dev/null 2>&1
rm -f -- "$out"/intro-*.png "$out/count"
# 340x300 around the screen centre (the logo is centred on what you see).
magick "$tmp/logo/frame-0000.png" -crop 340x300+790+390 +repage -strip "$out/logo.png"
magick "$tmp/ghost/frame-0000.png" -crop 340x300+790+390 +repage -strip "$out/ghost.png"
echo "rendered $out/logo.png $out/ghost.png"
