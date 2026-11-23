# Getting back to stock (caelestia-session-flow)

Backups of everything this project touches are in this folder, taken 2026-11-23 before any change.

## If you can't get to your desktop

1. Press Ctrl+Alt+F3. You get a text login. Type your username, then your password.
2. Run this. It turns off everything at once and brings back your old login screen:

       sudo /usr/lib/caelestia-session-flow/restore-stock.sh

   If that file doesn't exist yet, do it by hand:

       sudo rm -f /etc/sddm.conf.d/zz-caelestia-session-flow.conf
       sudo systemctl restart sddm

3. Ctrl+Alt+F1 takes you back to the login screen.

## If the lock screen is stuck

From Ctrl+Alt+F3, after logging in:

    loginctl list-sessions
    loginctl unlock-session <the number next to your user on seat0>

This is KDE's own way out. The session stays locked until you do this, nothing gets exposed.

## Piece by piece

- Login screen theme / auto-login: `sudo rm -f /etc/sddm.conf.d/zz-caelestia-session-flow.conf`
- "Start locked": `kwriteconfig6 --file kscreenlockerrc --group Daemon --key LockOnStart --delete`
- Lock screen look: `cp -a ~/.local/share/caelestia/backups/session-flow-2026-11-23/lockscreen/. ~/.local/share/plasma/shells/caelestia.desktop/contents/lockscreen/`
- Boot animation: `sudo plymouth-set-default-theme -R cachyos-bootanimation`
- Old /etc/sddm.conf.d: copies are in `etc-sddm.conf.d/` here.
