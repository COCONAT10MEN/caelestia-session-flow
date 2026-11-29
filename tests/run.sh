#!/bin/sh
# Runs the lock screen test in a throwaway folder laid out like the installed lock screen.
# Pass "boot" to test the boot path (temporarily hides the session's boot marker).
set -e
here="$(cd "$(dirname "$0")/.." && pwd)"
t="$(mktemp -d)"; trap 'rm -rf -- "$t"' EXIT
mkdir -p "$t/session-flow"
ln -s "$HOME/.local/share/plasma/shells/caelestia.desktop/contents/lockscreen/components" "$t/components"
cp "$here"/shared/*.qml "$here/lockscreen/SessionFlowLock.qml" "$t/session-flow/"
tf="${2:-tst_flow.qml}"; cp "$here/tests/$tf" "$t/"
m="${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow/booted"
[ "$1" = boot ] && [ -e "$m" ] && mv "$m" "$m.bak"
cd "$t" && timeout 60 /usr/lib/qt6/bin/qmltestrunner -input "$tf" 2>&1 | grep -E "^(PASS|FAIL|Totals)|rror|   Actual|   Loc|\[firstkey\]" || true
[ -e "$m.bak" ] && mv -f "$m.bak" "$m"
touch "$m"
