#!/usr/bin/env bash
# Takes Session Flow out again and puts everything back the way it was:
#     bash ~/.config/caelestia/plugins/caelestia-session-flow/uninstall.sh
set -uo pipefail

HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
SHELL_DIR="$CONFIG/quickshell/caelestia"
DEST="$CONFIG/caelestia/plugins/caelestia-session-flow"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia-session-flow"

if [ ! -t 0 ] && [ -z "${CSF_IN_TERMINAL:-}${CSF_NO_TERMINAL:-}" ] && command -v konsole >/dev/null; then
    export CSF_IN_TERMINAL=1
    exec konsole -e bash "$0" "$@"
fi
quit() { if [ -n "${CSF_IN_TERMINAL:-}" ]; then printf '\nPress Enter to close this window.'; read -r _; fi; exit "$1"; }

echo "This takes Session Flow out: normal login screen at boot, your old boot splash,"
echo "Caelestia's lock screen and Log out button back to stock."
printf 'Type yes to uninstall: '
read -r answer
[ "$answer" = yes ] || { echo "Cancelled, nothing changed."; quit 0; }

[ "$(id -u)" != 0 ] || { echo "Run this as yourself, not as root."; quit 1; }

echo "==> System part (asks for your password)"
if [ -x /usr/lib/caelestia-session-flow/restore-stock.sh ]; then
    sudo /usr/lib/caelestia-session-flow/restore-stock.sh || echo "The system part didn't fully undo (see above)."
else
    echo "Not installed, skipping."
fi

echo "==> Caelestia, the lock screen and the session"
for a in revert revert-env revert-unit revert-color; do
    printf '  %-13s %s\n' "$a" "$(python3 -I "$HERE/patch.py" "$a")"
done
printf '  %-13s %s\n' revert-shell "$(python3 -I "$HERE/patch.py" revert-shell "$SHELL_DIR")"
kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnStart --delete 2>/dev/null
rm -rf "$HOME/.local/lib/caelestia-session-flow" "${XDG_CACHE_HOME:-$HOME/.cache}/caelestia-session-flow"

echo "==> KDE's splash screen back to what you had"
if [ -f "$STATE/ksplash-before" ]; then
    engine="$(sed -n 1p "$STATE/ksplash-before")"; theme="$(sed -n 2p "$STATE/ksplash-before")"
    if [ -n "$engine" ]; then kwriteconfig6 --file ksplashrc --group KSplash --key Engine "$engine"; else kwriteconfig6 --file ksplashrc --group KSplash --key Engine --delete; fi
    if [ -n "$theme" ]; then kwriteconfig6 --file ksplashrc --group KSplash --key Theme "$theme"; else kwriteconfig6 --file ksplashrc --group KSplash --key Theme --delete; fi
fi
rm -rf "$STATE"

echo "==> Removing the plugin and restarting Caelestia"
cp "$HERE/restart-shell.sh" "${TMPDIR:-/tmp}/csf-restart-shell.sh" 2>/dev/null
[ "$HERE" = "$DEST" ] && rm -rf "$DEST"
systemd-run --user --collect --quiet sh "${TMPDIR:-/tmp}/csf-restart-shell.sh" "$SHELL_DIR/shell.qml" >/dev/null 2>&1 ||
    setsid -f sh "${TMPDIR:-/tmp}/csf-restart-shell.sh" "$SHELL_DIR/shell.qml" >/dev/null 2>&1

echo
echo "Done. Reboot to get your normal login back."
quit 0
