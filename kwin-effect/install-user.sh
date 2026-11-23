#!/bin/sh
# Installs the built KWin effect for this user. NEVER copy over the installed .so: KWin
# has it mapped, and overwriting a mapped library in place crashes KWin. Write a new file
# and rename it over the old one (the running KWin keeps the old one until next login).
set -e
here="$(cd "$(dirname "$0")" && pwd)"
dst="$HOME/.local/lib/caelestia-session-flow/plugins/kwin/effects/plugins"
mkdir -p "$dst"
tmp="$(mktemp "$dst/.caelestia_sessionflow.XXXXXX")"
install -m755 "$here/build/bin/kwin/effects/plugins/caelestia_sessionflow.so" "$tmp"
mv -f "$tmp" "$dst/caelestia_sessionflow.so"
echo "installed (KWin picks it up at the next login)"
