#!/bin/sh
# Opens the password card in a test window and reports the frame times right after it
# (the first time the card is drawn). Extra args = env, e.g. QT_LOGGING_RULES=...
set -e
here="$(cd "$(dirname "$0")/.." && pwd)"
t="$(mktemp -d)"; trap 'rm -rf -- "$t"' EXIT
mkdir -p "$t/session-flow"
ln -s "$HOME/.local/share/plasma/shells/caelestia.desktop/contents/lockscreen/components" "$t/components"
cp "$here"/shared/*.qml "$here/lockscreen/SessionFlowLock.qml" "$t/session-flow/"
cp "$here/tests/tst_cardframe.qml" "$t/"
[ -e "$HOME/.face" ] && cp "$HOME/.face" "$t/face"
cd "$t" && timeout 60 env "$@" /usr/lib/qt6/bin/qmltestrunner -input tst_cardframe.qml 2>&1
