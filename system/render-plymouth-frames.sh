#!/bin/sh
# Renders the boot splash picture into ~/.cache/caelestia-session-flow/plymouth/ghost.png:
# Caelestia's logo as a faint grey outline. The KWin effect and the lock screen show the
# very same picture after the boot splash, so nothing jumps.
# The plugin runs this a minute after start (cheap when nothing changed). If the picture
# changed and the system part is installed, it's handed to the splash updater (a small
# system service that puts it into the boot splash; see splash-sync). Run as your user.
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

# Nothing to do if the picture is newer than its drawing and the boot splash already has it.
fresh=1
for f in "$dir/boot/BootFrame.qml" "$dir/shared/CaelestiaLogo.qml"; do
    [ -s "$out/ghost.png" ] && [ ! "$f" -nt "$out/ghost.png" ] || fresh=""
done
if [ -n "$fresh" ] && { [ ! -d "$spool" ] || cmp -s "$out/ghost.png" "$theme/ghost.png"; }; then
    echo "unchanged"
    exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/ghost" "$out"
QML_XHR_ALLOW_FILE_READ=1 "$r" "$dir/boot/BootFrame.qml" 340 300 1 1 "$tmp/ghost" --home="$HOME" --crop --ghost >/dev/null 2>&1
[ -s "$tmp/ghost/frame-0000.png" ] || { echo "render failed" >&2; exit 1; }
rm -f -- "$out"/intro-*.png "$out/count" "$out/logo.png"

changed=""
if ! cmp -s "$tmp/ghost/frame-0000.png" "$out/ghost.png"; then
    cp -f "$tmp/ghost/frame-0000.png" "$out/.ghost.png.new" && mv -f "$out/.ghost.png.new" "$out/ghost.png"
    changed=1
fi
touch "$out/ghost.png" 2>/dev/null || true   # up to date as of now
# The boot splash keeps its own copy (inside the boot image): hand it the new picture.
if [ -d "$spool" ] && [ -w "$spool" ] && { [ -n "$changed" ] || ! cmp -s "$out/ghost.png" "$theme/ghost.png"; }; then
    cp -f "$out/ghost.png" "$spool/"
    date +%s > "$spool/ready"
    echo "rendered; handed to the boot splash updater"
    exit 0
fi
[ -n "$changed" ] && echo "rendered $out/ghost.png" || echo "unchanged"
