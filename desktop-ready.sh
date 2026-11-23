#!/bin/sh
# Tells the boot lock screen how far the desktop is. Runs when the shell has loaded its
# plugins (after its heavy start-up, the video wallpaper included):
#   shell-up       right away: the logo intro starts (it waits on black until then)
#   desktop-ready  once the CPU has been mostly idle (80%+) for 1.5 s in a row (the shell's
#                  lazy-loaded parts, the network and so on), at most 15 s: the lock
#                  screen opens up (it never opens before the logo intro has played).
d="${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow"
mkdir -p "$d"
touch "$d/shell-up"
[ -e "$d/desktop-ready" ] && exit 0
cpu() { awk '/^cpu /{ print $2+$3+$4+$5+$6+$7+$8, $5+$6 }' /proc/stat; }
set -- $(cpu); total=$1; idle=$2
calm=0; i=0
while [ "$i" -lt 60 ]; do
    sleep 0.25
    set -- $(cpu)
    dt=$(( $1 - total )); di=$(( $2 - idle )); total=$1; idle=$2
    if [ "$dt" -gt 0 ] && [ $(( di * 100 / dt )) -ge 80 ]; then calm=$((calm + 1)); else calm=0; fi
    [ "$calm" -ge 6 ] && break
    i=$((i + 1))
done
touch "$d/desktop-ready"
