#!/bin/sh
# Caelestia Session Flow: the system part (needs sudo once).
#
#   sudo sh ~/.config/caelestia/plugins/caelestia-session-flow/system/install.sh
#
# What it does:
#   - SDDM logs you in automatically into a hidden "Plasma, starts locked" session, so
#     boot goes straight from the boot splash to the lock screen (your password is still
#     needed, nothing is unlocked until you type it).
#   - SDDM uses Wayland with KWin (KDE's own setup; CachyOS ships it, a file in
#     /etc/sddm.conf.d had switched it to X11). The login screen only shows after a full
#     log out or for other desktops.
#   - The boot splash stays on screen until KDE draws (no black gap in between).
#   - Caelestia boot splash (Plymouth): the faint ghost of the logo at boot, which the
#     lock screen then fills in; the finished logo at shutdown, in your colours.
#   - The kernel starts your monitor at its desktop refresh rate (no blink later).
#   - KDE Wallet opens when you unlock (with automatic login there is no password at
#     login to open it with); same thing logging in normally does.
#
# Undo everything:  sudo /usr/lib/caelestia-session-flow/restore-stock.sh
set -eu

[ "$(id -u)" = 0 ] || { echo "Run this with sudo." >&2; exit 1; }
user="${SUDO_USER:-}"
[ -n "$user" ] && [ "$user" != root ] || { echo "Run this with sudo from your own account." >&2; exit 1; }
home="$(getent passwd "$user" | cut -d: -f6)"
here="$(cd "$(dirname "$0")" && pwd)"
frames="$home/.cache/caelestia-session-flow/plymouth"
state=/var/lib/caelestia-session-flow
stamp="$(date +%Y%m%d-%H%M%S)"

[ -s "$frames/logo.png" ] && [ -s "$frames/ghost.png" ] || { echo "Splash pictures missing. First run (as yourself): sh $here/render-plymouth-frames.sh" >&2; exit 1; }
command -v startplasma-wayland >/dev/null || { echo "Plasma (Wayland) not found." >&2; exit 1; }

echo "Backing up what this changes to $state/backup-$stamp"
mkdir -p "$state/backup-$stamp"
cp -a /etc/sddm.conf.d "$state/backup-$stamp/" 2>/dev/null || true
cp -a /etc/plymouth/plymouthd.conf "$state/backup-$stamp/" 2>/dev/null || true
cp -a /etc/sdboot-manage.conf "$state/backup-$stamp/" 2>/dev/null || true
echo "$user" > "$state/user"
[ -f "$state/old-plymouth-theme" ] || plymouth-set-default-theme > "$state/old-plymouth-theme" 2>/dev/null || true

echo "Installing the undo script"
install -Dm755 "$here/restore-stock.sh" /usr/lib/caelestia-session-flow/restore-stock.sh

echo "Installing the 'starts locked' session"
install -Dm755 "$here/start-locked" /usr/lib/caelestia-session-flow/start-locked
rm -f /usr/lib/caelestia-session-flow/wait-for-splash
install -Dm644 "$here/caelestia-session-flow.desktop" /usr/share/caelestia-session-flow/wayland-sessions/caelestia-session-flow.desktop

echo "KDE Wallet: open it with your password when you unlock (lock screen's PAM check)"
install -Dm755 "$here/kwallet-unlock" /usr/lib/caelestia-session-flow/kwallet-unlock
if [ -e /etc/pam.d/kde ] && ! grep -q "Caelestia Session Flow" /etc/pam.d/kde; then
    cp -a /etc/pam.d/kde "$state/backup-$stamp/pam.d-kde"
fi
install -Dm644 "$here/pam-kde" /etc/pam.d/kde

echo "SDDM: automatic login, Wayland with KWin"
tmp="$(mktemp)"
cat > "$tmp" <<EOF
# Written by Caelestia Session Flow. Delete this file to go back to your old login.
[Autologin]
User=$user
Session=caelestia-session-flow.desktop
Relogin=false

[General]
DisplayServer=wayland
GreeterEnvironment=QML_XHR_ALLOW_FILE_READ=1,QT_WAYLAND_SHELL_INTEGRATION=layer-shell

[Wayland]
CompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1
SessionDir=/usr/local/share/wayland-sessions,/usr/share/wayland-sessions,/usr/share/caelestia-session-flow/wayland-sessions
EOF
install -Dm644 "$tmp" /etc/sddm.conf.d/zz-caelestia-session-flow.conf
rm -f "$tmp"

echo "Boot splash hand-over (Plymouth stays up until KDE draws)"
mkdir -p /etc/systemd/system/sddm.service.d
cat > /etc/systemd/system/sddm.service.d/caelestia-session-flow.conf <<'EOF'
# Written by Caelestia Session Flow: keep the boot splash on screen until KDE draws,
# instead of quitting it before SDDM starts (same thing GDM does).
[Unit]
Conflicts=plymouth-quit.service
OnFailure=plymouth-quit.service

[Service]
ExecStartPre=-/usr/bin/plymouth deactivate
ExecStartPost=-/bin/sh -c '(sleep 15; /usr/bin/plymouth quit --retain-splash) >/dev/null 2>&1 &'
EOF
systemctl daemon-reload

# (older versions boosted the splash's priority; not needed now that it stays black)
if [ -f /etc/systemd/system/caelestia-session-flow-splash.service ]; then
    systemctl disable caelestia-session-flow-splash.service >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/caelestia-session-flow-splash.service /usr/lib/caelestia-session-flow/splash-priority
    systemctl daemon-reload
fi

echo "Boot splash theme"
theme=/usr/share/plymouth/themes/caelestia-session-flow
rm -rf "$theme"
install -d "$theme"
install -m644 "$here/plymouth/caelestia-session-flow.plymouth" "$theme/"
install -m644 "$here/plymouth/caelestia-session-flow.script" "$theme/"
install -m644 "$frames/logo.png" "$theme/logo.png"
install -m644 "$frames/ghost.png" "$theme/ghost.png"

echo "Boot splash follows your colours (updated in the background when they change)"
install -Dm755 "$here/splash-sync" /usr/lib/caelestia-session-flow/splash-sync
install -Dm644 "$here/caelestia-session-flow-splash-sync.service" /etc/systemd/system/caelestia-session-flow-splash-sync.service
install -Dm644 "$here/caelestia-session-flow-splash-sync.path" /etc/systemd/system/caelestia-session-flow-splash-sync.path
install -d -m755 -o "$user" -g "$(id -gn "$user")" "$state/splash-pending"
systemctl daemon-reload
systemctl enable --now caelestia-session-flow-splash-sync.path >/dev/null 2>&1 || true

echo "Boot pre-load (the shell and lock screen start warm)"
install -Dm755 "$here/preload" /usr/lib/caelestia-session-flow/preload
sed -e "s|@USER@|$user|" -e "s|@HOME@|$home|" "$here/caelestia-session-flow-preload.service" > /etc/systemd/system/caelestia-session-flow-preload.service
chmod 644 /etc/systemd/system/caelestia-session-flow-preload.service
systemctl daemon-reload
systemctl enable caelestia-session-flow-preload.service >/dev/null 2>&1 || true

echo "Kernel: start the monitor at its desktop refresh rate"
param=""
conn="$(for c in /sys/class/drm/card*-*; do [ "$(cat "$c/status" 2>/dev/null)" = connected ] && basename "$c" | sed 's/^card[0-9]*-//' && break; done)"
if [ -n "$conn" ] && [ -f "$home/.config/kwinoutputconfig.json" ]; then
    param="$(python3 -I - "$home/.config/kwinoutputconfig.json" "$conn" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
for section in data:
    if section.get("name") != "outputs":
        continue
    for o in section.get("data", []):
        if o.get("connectorName") != sys.argv[2]:
            continue
        m = o.get("mode", {})
        c = m.get("cvt") or {}
        w, h, clock, ht, vt = c.get("hdisplay"), c.get("vdisplay"), c.get("clock"), c.get("htotal"), c.get("vtotal")
        if w and h and clock and ht and vt:
            hz = round(clock * 1000 / (ht * vt))
            print(f"video={sys.argv[2]}:{w}x{h}@{hz}")
            sys.exit(0)
PY
)" || param=""
fi
if [ -n "$param" ] && [ -f /etc/sdboot-manage.conf ] && ! grep -q "video=$conn:" /etc/sdboot-manage.conf; then
    sed -i "s|^LINUX_OPTIONS=\"\(.*\)\"|LINUX_OPTIONS=\"\1 $param\"|" /etc/sdboot-manage.conf
    echo "$param" > "$state/added-video-param"
    sdboot-manage gen >/dev/null
    echo "  added $param"
else
    echo "  skipped (already set, or not a systemd-boot + sdboot-manage system)"
fi

echo "Setting the boot splash and rebuilding the initramfs (this takes a bit)"
plymouth-set-default-theme -R caelestia-session-flow >/dev/null

echo
echo "Done. Reboot to see it."
echo "Undo everything: sudo /usr/lib/caelestia-session-flow/restore-stock.sh"
