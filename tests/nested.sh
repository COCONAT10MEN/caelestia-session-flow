#!/bin/sh
# Starts a nested KWin (a window on your desktop) that boots straight into KDE's real screen
# locker with this project's lock screen and KWin effect, isolated from your session: own
# D-Bus, own config/data folders (in ~/.cache/caelestia-session-flow/nested-test).
#   tests/nested.sh start [boot]   (boot = play the boot intro; touch desktop-ready yourself)
#   tests/nested.sh stop
# Log: journalctl --user -u csf-nested
set -e
here="$(cd "$(dirname "$0")/.." && pwd)"
n="$HOME/.cache/caelestia-session-flow/nested-test"
r="${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow"
case "$1" in
start)
    rm -rf "$n"; mkdir -p "$n/config" "$n/data/plasma/shells"
    cp -a "$HOME/.local/share/plasma/shells/caelestia.desktop" "$n/data/plasma/shells/csf-test.desktop"
    sed -i 's/"Id": "caelestia.desktop"/"Id": "csf-test.desktop"/' "$n/data/plasma/shells/csf-test.desktop/metadata.json"
    l="$n/data/plasma/shells/csf-test.desktop/contents/lockscreen"
    # the copy may already carry the patch; start from Caelestia's original either way
    [ -f "$l/LockScreen.qml.csf-orig" ] && cp "$l/LockScreen.qml.csf-orig" "$l/LockScreen.qml"
    python3 -I "$here/patch.py" apply "$l" >/dev/null
    for f in kscreenlockerrc kdeglobals kwinrc kwinoutputconfig.json; do cp "$HOME/.config/$f" "$n/config/" 2>/dev/null || true; done
    printf '[Shell]\nShellPackage=csf-test.desktop\n' > "$n/config/plasmashellrc"
    if [ "$2" = boot ]; then
        mkdir -p "$r"
        for m in booted desktop-ready revealed shell-up; do [ -e "$r/$m" ] && mv -f "$r/$m" "$r/$m.keep"; done
    fi
    cat > "$n/run.sh" <<EOS
#!/bin/sh
export XDG_CONFIG_HOME="$n/config" XDG_DATA_HOME="$n/data"
export QT_PLUGIN_PATH="$here/kwin-effect/build/bin:/usr/lib/qt6/plugins" QT_FORCE_STDERR_LOGGING=1
# the lock state for the shell's unlock intro goes here, never to your real shell
export CSF_SHELL_STATE_DIR="$n/shell-state"
mkdir -p "\$CSF_SHELL_STATE_DIR"
exec dbus-run-session -- kwin_wayland --socket wayland-csf --width 1600 --height 900 --lockscreen --no-global-shortcuts --no-kactivities --exit-with-session "sleep 600"
EOS
    chmod +x "$n/run.sh"
    systemctl --user reset-failed csf-nested 2>/dev/null || true
    systemd-run --user --unit=csf-nested --quiet "$n/run.sh"
    ;;
stop)
    systemctl --user stop csf-nested 2>/dev/null || true
    for m in booted desktop-ready revealed shell-up; do [ -e "$r/$m.keep" ] && mv -f "$r/$m.keep" "$r/$m"; done
    touch "$r/booted"
    ;;
esac
