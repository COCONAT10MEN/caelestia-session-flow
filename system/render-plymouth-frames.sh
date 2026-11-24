#!/bin/sh
# Renders the boot splash pictures, in your Material You colours, into
# ~/.cache/caelestia-session-flow/plymouth/:
#   logo.png   shutdown/reboot: Caelestia's logo at rest, centred
#   ghost.png  boot: the logo as a faint hollow outline; the KWin effect and the lock
#              screen show the very same one after it
# The plugin runs this when your colours change. If a picture changed and the system
# part is installed, it is handed to the splash updater (a small system service that
# puts it into the boot splash; see splash-sync). Run as your user.
set -e
dir="$(cd "$(dirname "$0")/.." && pwd)"
r=""
for c in "$dir/bin/qmlrender" "$dir/tools/qmlrender/build/qmlrender" /usr/lib/caelestia-session-flow/qmlrender; do
    [ -x "$c" ] && r="$c" && break
done
[ -n "$r" ] || { echo "qmlrender not found" >&2; exit 1; }
out="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-session-flow/plymouth"
spool=/var/lib/caelestia-session-flow/splash-pending
theme=/usr/share/plymouth/themes/caelestia-session-flow
scheme="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia/scheme.json"

# Nothing to do if the pictures are newer than your colours and their sources, and the
# boot splash already has them (no rendering at all, so this is cheap to call).
fresh=1
for f in "$scheme" "$dir/boot/BootFrame.qml" "$dir/shared/CaelestiaLogo.qml"; do
    [ -s "$out/ghost.png" ] && [ -s "$out/logo.png" ] && [ ! "$f" -nt "$out/ghost.png" ] || fresh=""
done
if [ -n "$fresh" ] && { [ ! -d "$spool" ] || { cmp -s "$out/ghost.png" "$theme/ghost.png" && cmp -s "$out/logo.png" "$theme/logo.png"; }; }; then
    echo "unchanged"
    exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/logo" "$tmp/ghost" "$out"
QML_XHR_ALLOW_FILE_READ=1 "$r" "$dir/boot/BootFrame.qml" 340 300 1 1 "$tmp/logo" --home="$HOME" --crop >/dev/null 2>&1
QML_XHR_ALLOW_FILE_READ=1 "$r" "$dir/boot/BootFrame.qml" 340 300 1 1 "$tmp/ghost" --home="$HOME" --crop --ghost >/dev/null 2>&1
[ -s "$tmp/logo/frame-0000.png" ] && [ -s "$tmp/ghost/frame-0000.png" ] || { echo "render failed" >&2; exit 1; }
rm -f -- "$out"/intro-*.png "$out/count"

changed=""
for n in logo ghost; do
    if ! cmp -s "$tmp/$n/frame-0000.png" "$out/$n.png"; then
        cp -f "$tmp/$n/frame-0000.png" "$out/.$n.png.new" && mv -f "$out/.$n.png.new" "$out/$n.png"
        changed=1
    fi
done
touch "$out/logo.png" "$out/ghost.png" 2>/dev/null || true   # up to date as of now
# The boot splash keeps its own copy (inside the boot image): hand it the new pictures.
if [ -d "$spool" ] && [ -w "$spool" ]; then
    if [ -n "$changed" ] || ! cmp -s "$out/ghost.png" "$theme/ghost.png" || ! cmp -s "$out/logo.png" "$theme/logo.png"; then
        cp -f "$out/logo.png" "$out/ghost.png" "$spool/"
        date +%s > "$spool/ready"
        echo "rendered; handed to the boot splash updater"
        exit 0
    fi
fi
[ -n "$changed" ] && echo "rendered $out/logo.png $out/ghost.png" || echo "unchanged"
