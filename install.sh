#!/usr/bin/env bash
# Session Flow installer. Double-click "Install" in the unzipped folder, or run:
#     bash install.sh
# Undo it all later with:
#     bash ~/.config/caelestia/plugins/caelestia-session-flow/uninstall.sh
set -uo pipefail

SRC="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
SHELL_DIR="$CONFIG/quickshell/caelestia"
ID=caelestia-session-flow
DEST="$CONFIG/caelestia/plugins/$ID"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia-session-flow"
VERSION=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$SRC/metadata.json" 2>/dev/null || echo "?")

# Opened by double-click without a terminal? Open one, so you can see what's going on.
if [ ! -t 0 ] && [ -z "${CSF_IN_TERMINAL:-}${CSF_NO_TERMINAL:-}" ]; then
    export CSF_IN_TERMINAL=1
    for t in konsole kgx gnome-terminal alacritty kitty foot xterm; do
        command -v "$t" >/dev/null || continue
        case "$t" in
            konsole) exec konsole -e bash "$0" "$@" ;;
            gnome-terminal) exec gnome-terminal -- bash "$0" "$@" ;;
            *) exec "$t" -e bash "$0" "$@" ;;
        esac
    done
fi

bold=$'\e[1m'; dim=$'\e[2m'; red=$'\e[31m'; yel=$'\e[33m'; grn=$'\e[32m'; off=$'\e[0m'
say() { printf '%s\n' "$*"; }
step() { printf '\n%s==>%s %s\n' "$bold" "$off" "$*"; }
quit() { # $1 = exit code
    if [ -n "${CSF_IN_TERMINAL:-}" ]; then printf '\nPress Enter to close this window.'; read -r _; fi
    exit "$1"
}
fail() { printf '\n%sCouldn'"'"'t install:%s %s\n' "$red" "$off" "$*"; quit 1; }

clear 2>/dev/null
say "${bold}Session Flow $VERSION for Caelestia KDE${off}"
say "Boot, login and desktop as one smooth Caelestia animation."
say
say "${yel}${bold}Read this first, it changes how your PC starts:${off}"
say
say " ${bold}*${off} Your lock screen becomes your login screen. The PC boots straight into a locked"
say "   KDE session and you unlock it with your password, like waking it from sleep."
say "   Autologin only starts KDE; nothing opens up until you type the password."
say " ${bold}*${off} That ${bold}locks you into KDE Plasma + Caelestia${off}. There's no login screen or"
say "   session picker at boot anymore. Want GNOME, Hyprland or anything else? Do a full"
say "   log out to get SDDM back, or uninstall this first."
say " ${bold}*${off} \"Log out\" in Caelestia's session menu now locks instead (your apps stay open)."
say " ${bold}*${off} It changes system files (needs sudo): SDDM (autologin, Wayland), the boot splash"
say "   (Plymouth, rebuilds your initramfs), the lock screen's PAM file, a couple of systemd"
say "   services, and on systemd-boot + sdboot-manage a kernel option so your monitor"
say "   starts at its real refresh rate. KDE's own splash screen gets set to None."
say "   Everything it changes is backed up, and the uninstaller puts it all back."
say " ${bold}*${off} Tested on CachyOS (Arch), KDE Plasma 6.8, Caelestia KDE 2.7.6, NVIDIA. Other"
say "   Arch-based setups should be fine. Anything else: no promises."
say
say "If something goes wrong and you can't reach your desktop: press Ctrl+Alt+F3, log in"
say "there and run:  ${bold}sudo /usr/lib/caelestia-session-flow/restore-stock.sh${off}"
say
printf 'Type %syes%s to install, anything else to cancel: ' "$bold" "$off"
read -r answer
[ "$answer" = yes ] || { say "Cancelled, nothing changed."; quit 0; }

# ---- Checks ----
step "Checking your system"
[ "$(id -u)" != 0 ] || fail "run this as yourself, not as root (it asks for sudo when it needs it)."
[ -f "$SRC/metadata.json" ] && [ -f "$SRC/main.qml" ] || fail "the files are incomplete. Unzip the whole zip again."
[ -f "$SHELL_DIR/shell.qml" ] || fail "Caelestia KDE isn't installed (no $SHELL_DIR). Install it first."
command -v startplasma-wayland >/dev/null || fail "KDE Plasma (Wayland) isn't installed."
[ -x /usr/lib/kscreenlocker_greet ] || [ -x /usr/libexec/kscreenlocker_greet ] || fail "KDE's screen locker (kscreenlocker) is missing."
command -v sddm >/dev/null || fail "this needs SDDM as your login manager."
command -v sudo >/dev/null || fail "sudo is missing."
command -v systemctl >/dev/null || fail "this needs systemd."

need=()
command -v plymouth-set-default-theme >/dev/null || need+=(plymouth)
command -v inotifywait >/dev/null || need+=(inotify-tools)
command -v cmake >/dev/null || need+=(cmake)
command -v c++ >/dev/null || need+=(base-devel)
[ -f /usr/share/ECM/cmake/ECMConfig.cmake ] || need+=(extra-cmake-modules)
[ -f /usr/lib/cmake/KWin/KWinConfig.cmake ] || [ -f /usr/lib64/cmake/KWin/KWinConfig.cmake ] || need+=(kwin)
command -v python3 >/dev/null || need+=(python)
if [ ${#need[@]} -gt 0 ]; then
    command -v pacman >/dev/null || fail "missing: ${need[*]} (package names are Arch's). Install them and run this again."
    say "Needs a few packages first: ${need[*]}"
    sudo pacman -S --needed --noconfirm "${need[@]}" || fail "couldn't install ${need[*]}."
fi
if ! grep -qw splash /proc/cmdline; then
    say "${yel}Note:${off} your kernel command line has no \"splash\", so the boot splash won't show."
    say "      Everything else works. Add \"quiet splash\" to your boot entry if you want it."
fi
say "${grn}OK${off}"

# ---- Build (the KWin effect and the little picture renderer) ----
step "Building the KWin effect (takes a minute)"
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT
cmake -S "$SRC/kwin-effect" -B "$build/effect" -DCMAKE_BUILD_TYPE=Release >"$build/effect.log" 2>&1 &&
    cmake --build "$build/effect" -j"$(nproc)" >>"$build/effect.log" 2>&1 ||
    { tail -n 25 "$build/effect.log"; fail "the KWin effect didn't build (log above)."; }
step "Building the splash renderer"
cmake -S "$SRC/tools/qmlrender" -B "$build/qmlrender" -DCMAKE_BUILD_TYPE=Release >"$build/qmlrender.log" 2>&1 &&
    cmake --build "$build/qmlrender" -j"$(nproc)" >>"$build/qmlrender.log" 2>&1 ||
    { tail -n 25 "$build/qmlrender.log"; fail "the splash renderer didn't build (log above)."; }

# ---- The Caelestia plugin ----
step "Putting the plugin into Caelestia"
mkdir -p "$(dirname "$DEST")" "$STATE" || fail "can't write to $(dirname "$DEST")."
tmp="$(mktemp -d "$(dirname "$DEST")/.$ID-install.XXXXXX")" || fail "can't write to $(dirname "$DEST")."
cp -a "$SRC/." "$tmp/" || { rm -rf "$tmp"; fail "couldn't copy the files."; }
rm -rf "$tmp/.git" "$tmp/Install.desktop"
mkdir -p "$tmp/bin" && install -m755 "$build/qmlrender/qmlrender" "$tmp/bin/qmlrender"
if [ -e "$DEST" ]; then
    [ -f "$DEST/patch.py" ] && python3 -I "$DEST/patch.py" revert-shell "$SHELL_DIR" >/dev/null 2>&1
    rm -rf "$STATE/previous" && mv "$DEST" "$STATE/previous"
fi
mv "$tmp" "$DEST" || fail "couldn't put the plugin in place."
chmod +x "$DEST"/*.sh "$DEST"/system/*.sh 2>/dev/null

# KWin effect: a new file renamed into place (never copied over one KWin has loaded).
fx="$HOME/.local/lib/caelestia-session-flow/plugins/kwin/effects/plugins"
mkdir -p "$fx"
t="$(mktemp "$fx/.caelestia_sessionflow.XXXXXX")"
install -m755 "$build/effect/bin/kwin/effects/plugins/caelestia_sessionflow.so" "$t" && mv -f "$t" "$fx/caelestia_sessionflow.so" ||
    fail "couldn't install the KWin effect."

say "Lock screen, shell intro, session environment, colour tool:"
for a in apply apply-env apply-unit apply-color; do
    printf '  %-12s %s\n' "$a" "$(python3 -I "$DEST/patch.py" "$a")"
done
printf '  %-12s %s\n' apply-shell "$(python3 -I "$DEST/patch.py" apply-shell "$SHELL_DIR")"

step "Turning KDE's own splash screen off (the boot animation replaces it)"
if [ ! -f "$STATE/ksplash-before" ]; then
    printf '%s\n%s\n' "$(kreadconfig6 --file ksplashrc --group KSplash --key Engine)" \
        "$(kreadconfig6 --file ksplashrc --group KSplash --key Theme)" > "$STATE/ksplash-before"
fi
kwriteconfig6 --file ksplashrc --group KSplash --key Engine none
kwriteconfig6 --file ksplashrc --group KSplash --key Theme None

step "Drawing the boot splash picture"
sh "$DEST/system/render-plymouth-frames.sh" || fail "couldn't draw the boot splash picture."

# ---- System part ----
step "System part (asks for your password; rebuilding the initramfs takes a bit)"
sudo sh "$DEST/system/install.sh" || fail "the system part failed (message above). Undo with: bash $DEST/uninstall.sh"

step "Restarting Caelestia"
systemd-run --user --collect --quiet sh "$DEST/restart-shell.sh" "$SHELL_DIR/shell.qml" >/dev/null 2>&1 ||
    setsid -f sh "$DEST/restart-shell.sh" "$SHELL_DIR/shell.qml" >/dev/null 2>&1

say
say "${grn}${bold}Done.${off} Reboot to see it (the KWin part loads at your next login)."
say "Undo everything:  ${bold}bash $DEST/uninstall.sh${off}"
quit 0
