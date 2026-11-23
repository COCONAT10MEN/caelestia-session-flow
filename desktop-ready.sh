#!/bin/sh
# Tells the boot lock screen the desktop has finished loading, so it only opens up once
# nothing is busy behind it. Runs once when the shell starts: waits until the CPU has been
# mostly idle (over 75%) for about a second, at most 10 s, then touches the marker.
d="${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow"
mkdir -p "$d"
[ -e "$d/desktop-ready" ] && exit 0
cpu() { awk '/^cpu /{ print $2+$3+$4+$5+$6+$7+$8, $5+$6 }' /proc/stat; }
set -- $(cpu); total=$1; idle=$2
calm=0; i=0
while [ "$i" -lt 40 ]; do
    sleep 0.25
    set -- $(cpu)
    dt=$(( $1 - total )); di=$(( $2 - idle )); total=$1; idle=$2
    if [ "$dt" -gt 0 ] && [ $(( di * 100 / dt )) -ge 75 ]; then calm=$((calm + 1)); else calm=0; fi
    [ "$calm" -ge 4 ] && break
    i=$((i + 1))
done
touch "$d/desktop-ready"
