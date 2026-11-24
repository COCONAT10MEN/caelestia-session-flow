#!/bin/sh
# Caelestia Session Flow: puts the system part back the way it was.
# Run with sudo, also from a text console (Ctrl+Alt+F3):
#     sudo /usr/lib/caelestia-session-flow/restore-stock.sh
# Turns off: automatic login, the "start locked" session, SDDM's Wayland mode (back to
# your old setting), the boot splash hand-over, the Caelestia boot splash and the 180 Hz
# kernel setting. Your lock screen plugin is separate (see its README).
set -u
[ "$(id -u)" = 0 ] || { echo "Run this with sudo." >&2; exit 1; }

rm -f /etc/sddm.conf.d/zz-caelestia-session-flow.conf
if grep -q "Caelestia Session Flow" /etc/pam.d/kde 2>/dev/null; then
    rm -f /etc/pam.d/kde
    echo "- lock screen password check: back to KDE's own (/usr/lib/pam.d/kde)"
fi
echo "- automatic login and SDDM settings: back to yours"

if [ -f /etc/systemd/system/caelestia-session-flow-splash.service ]; then
    systemctl disable caelestia-session-flow-splash.service >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/caelestia-session-flow-splash.service
    systemctl daemon-reload
fi
if [ -f /etc/systemd/system/sddm.service.d/caelestia-session-flow.conf ]; then
    rm -f /etc/systemd/system/sddm.service.d/caelestia-session-flow.conf
    rmdir /etc/systemd/system/sddm.service.d 2>/dev/null || true
    systemctl daemon-reload
    echo "- boot splash hand-over: removed"
fi

if grep -q 'video=DP-[0-9]*:[^ "]*@' /etc/sdboot-manage.conf 2>/dev/null && [ -f /var/lib/caelestia-session-flow/added-video-param ]; then
    param="$(cat /var/lib/caelestia-session-flow/added-video-param)"
    sed -i "s| $param||" /etc/sdboot-manage.conf
    sdboot-manage gen >/dev/null 2>&1 || echo "  (run 'sudo sdboot-manage gen' yourself)"
    echo "- kernel setting $param: removed"
fi

old="$(cat /var/lib/caelestia-session-flow/old-plymouth-theme 2>/dev/null)"
if [ "$(plymouth-set-default-theme 2>/dev/null)" = "caelestia-session-flow" ]; then
    echo "- boot splash: back to ${old:-cachyos-bootanimation} (rebuilding the initramfs, this takes a bit)"
    plymouth-set-default-theme -R "${old:-cachyos-bootanimation}" >/dev/null
fi
rm -rf /usr/share/plymouth/themes/caelestia-session-flow
systemctl disable --now caelestia-session-flow-splash-sync.path >/dev/null 2>&1 || true
rm -f /etc/systemd/system/caelestia-session-flow-splash-sync.path /etc/systemd/system/caelestia-session-flow-splash-sync.service /usr/lib/caelestia-session-flow/splash-sync
rm -rf /var/lib/caelestia-session-flow/splash-pending
systemctl disable caelestia-session-flow-preload.service >/dev/null 2>&1 || true
rm -f /etc/systemd/system/caelestia-session-flow-preload.service /usr/lib/caelestia-session-flow/preload
systemctl daemon-reload

user="$(cat /var/lib/caelestia-session-flow/user 2>/dev/null)"
if [ -n "$user" ]; then
    sudo -u "$user" kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnStart --delete 2>/dev/null || true
fi

rm -rf /usr/share/caelestia-session-flow
rm -rf /usr/lib/caelestia-session-flow
echo "Done. Reboot (or: sudo systemctl restart sddm) to see your old login."
