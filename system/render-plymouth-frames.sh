#!/bin/sh
# Renders the boot splash (Caelestia's logo intro + "Caelestia KDE") in your current
# colours into ~/.cache/caelestia-session-flow/plymouth/. Run as your user; the sudo
# install step copies these into the Plymouth theme.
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
QML_XHR_ALLOW_FILE_READ=1 "$r" "$dir/boot/BootFrame.qml" 1920 1080 50 3.0 "$tmp" --home="$HOME" --intro >/dev/null 2>&1
rm -rf -- "$out"; mkdir -p "$out"
# Only the logo area changes; keep the frames small (420x390 around it).
i=0
for f in "$tmp"/frame-*.png; do
    magick "$f" -crop 420x390+750+312 +repage -strip "$out/intro-$i.png"
    i=$((i + 1))
done
echo "$i" > "$out/count"
echo "rendered $i frames into $out"
