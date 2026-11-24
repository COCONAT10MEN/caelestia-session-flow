#!/bin/sh
# Caelestia Session Flow: reads the keyboard compose files into memory when the lock
# screen starts. Qt (through libxkbcommon) loads them the first time a key goes into a
# text field; right after boot, reading them from disk at that moment stalled the lock
# screen for ~50 ms on the first typed password character. Only reads, writes nothing.
r="${XLOCALEDIR:-/usr/share/X11/locale}"
l="${LC_ALL:-${LC_CTYPE:-${LANG:-C}}}"
# The same lookup libxkbcommon does: the locale (or its alias) -> its Compose file.
a=$(grep -m1 "^$l[[:space:]:]" "$r/locale.alias" 2>/dev/null | sed 's/^[^[:space:]]*[[:space:]]*//')
files="$r/compose.dir $r/locale.alias $r/locale.dir"
for x in "$l" "$a"; do
    [ -n "$x" ] || continue
    f=$(grep -m1 "[[:space:]]$x\$" "$r/compose.dir" 2>/dev/null | sed "s/[:[:space:]].*//")
    [ -n "$f" ] && files="$files $r/$f"
done
cat $files ${XCOMPOSEFILE:+"$XCOMPOSEFILE"} "$HOME/.XCompose" "${XDG_CONFIG_HOME:-$HOME/.config}/XCompose" >/dev/null 2>&1
exit 0
