#!/bin/sh
# Runs before Caelestia's shell starts (systemd drop-in). At a Session Flow boot it waits
# until the boot logo's intro has finished, so the shell's heavy start-up (creating its
# windows, starting the wallpaper video) can't make the logo stutter. It costs about half
# a second at boot; any other shell start goes straight through.
#
# A Session Flow boot is when "lock on start" is still set: the boot login turns it on and
# the plugin turns it off as soon as the shell runs.
[ "$(kreadconfig6 --file kscreenlockerrc --group Daemon --key LockOnStart 2>/dev/null)" = "true" ] || exit 0
d="${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow"
mkdir -p "$d"
i=0
while [ ! -e "$d/intro-done" ] && [ "$i" -lt 60 ]; do   # at most 6 s
    sleep 0.1
    i=$((i + 1))
done
exit 0
