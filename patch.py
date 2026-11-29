#!/usr/bin/env python3
"""Caelestia Session Flow: puts the session-flow lock screen into Caelestia's lock screen.

Caelestia's KDE lock screen lives in its Plasma shell package
(~/.local/share/plasma/shells/caelestia.desktop/contents/lockscreen) and caelestia-update
reinstalls it, so this runs on every shell start and is safe to run again and again.

apply:  LockScreen.qml -> LockScreen.qml.csf-orig (the original, kept untouched)
        our LockScreen.qml (loads session-flow/, falls back to Caelestia's own UI)
        session-flow/       (our QML, copied from this plugin)
revert: puts the original LockScreen.qml back and removes session-flow/.

It also turns the shell's session-menu "Log out" button into "lock": the lock screen is
the login screen now, so logging out goes back to it while KDE and your apps keep running.
And it adds the unlock intro: while locked, the frame, the bar and the desktop's icons and
widgets are put away; after unlocking they come back in order (shell/SessionFlowIntro.qml).

Usage:
    patch.py apply  [lockscreen dir]   -> OK | PATCHED | FAILED: <reason>
    patch.py revert [lockscreen dir]   -> REVERTED | NOTHING
    patch.py status [lockscreen dir]   -> APPLIED | MISSING
    patch.py apply-shell  <shell dir>  -> OK | PATCHED | FAILED: <reason>
    patch.py revert-shell <shell dir>  -> REVERTED | NOTHING
    patch.py revert-systemd            -> REVERTED | NOTHING  (removes the old "shell waits for
                                          the boot logo" drop-in; the logo waits for the shell now)
    patch.py apply-unit / revert-unit  -> Caelestia's shell starts once Plasma's core is up
    patch.py apply-env  / revert-env   -> the session environment file (KWin effect path,
                                          PowerDevil without its DDC monitor probe)
    patch.py apply-color / revert-color -> Caelestia's colour tool leaves KDE alone when the
                                          palette did not change (no desktop-wide redraw)
"""

import filecmp
import os
import shutil
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
MARK = "caelestia-session-flow"
DEFAULT_DIR = os.path.expanduser("~/.local/share/plasma/shells/caelestia.desktop/contents/lockscreen")


def ours_files():
    """Our files for session-flow/: the lock screen, the shared components and its helper scripts."""
    files = {}
    for sub in ("shared", "lockscreen"):
        d = os.path.join(HERE, sub)
        for name in sorted(os.listdir(d)):
            if (name.endswith(".qml") and name != "LockScreen.qml") or (sub == "lockscreen" and name.endswith(".sh")):
                files[name] = os.path.join(d, name)
    return files


def write_atomic(path, data):
    d = os.path.dirname(path)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".csf-")
    with os.fdopen(fd, "wb") as f:
        f.write(data)
    os.replace(tmp, path)


def is_ours(path):
    try:
        with open(path, encoding="utf-8") as f:
            return MARK in f.read(400)
    except OSError:
        return False


def apply(lock_dir):
    main = os.path.join(lock_dir, "LockScreen.qml")
    orig = main + ".csf-orig"
    ui = os.path.join(lock_dir, "LockScreenUi.qml")
    if not os.path.isfile(ui):
        return "FAILED: Caelestia's lock screen was not found at " + lock_dir
    changed = False

    # Keep the original (a fresh one after every Caelestia update) next to ours.
    if os.path.isfile(main) and not is_ours(main):
        shutil.copy2(main, orig)
        changed = True
    if not os.path.isfile(orig):
        return "FAILED: no original LockScreen.qml to keep"

    with open(os.path.join(HERE, "lockscreen", "LockScreen.qml"), "rb") as f:
        want = f.read()
    try:
        with open(main, "rb") as f:
            have = f.read()
    except OSError:
        have = b""
    if have != want:
        write_atomic(main, want)
        changed = True

    sf = os.path.join(lock_dir, "session-flow")
    os.makedirs(sf, exist_ok=True)
    wanted = ours_files()
    for name, src in wanted.items():
        dst = os.path.join(sf, name)
        if not os.path.isfile(dst) or not filecmp.cmp(src, dst, shallow=False):
            with open(src, "rb") as f:
                write_atomic(dst, f.read())
            changed = True
    for name in os.listdir(sf):
        if name not in wanted:
            os.remove(os.path.join(sf, name))
            changed = True
    return "PATCHED" if changed else "OK"


def revert(lock_dir):
    main = os.path.join(lock_dir, "LockScreen.qml")
    orig = main + ".csf-orig"
    did = False
    if os.path.isfile(orig):
        os.replace(orig, main)
        did = True
    sf = os.path.join(lock_dir, "session-flow")
    if os.path.isdir(sf):
        shutil.rmtree(sf)
        did = True
    return "REVERTED" if did else "NOTHING"


def status(lock_dir):
    return "APPLIED" if is_ours(os.path.join(lock_dir, "LockScreen.qml")) else "MISSING"


# The session menu's Log out button (modules/session/Content.qml).
LOGOUT_STOCK = 'command: ["sh", "-c", "qdbus6 org.kde.Shutdown /Shutdown org.kde.Shutdown.logout 2>/dev/null"]'
LOGOUT_OURS = 'command: ["loginctl", "lock-session"] // ' + MARK + ': was ' + LOGOUT_STOCK.replace("command: ", "")

# The unlock intro: while locked, the frame, the bar and the desktop's icons/widgets are
# put away; after unlocking they come back in order (shell/SessionFlowIntro.qml).
INTRO_EDITS = [
    ("modules/drawers/ContentWindow.qml",
     "    property real fsTransitionProg: hasFullscreen ? 1 : 0\n",
     "    property real fsTransitionProg: (hasFullscreen || SessionFlowIntro.frameHidden) ? 1 : 0 // " + MARK + ": was hasFullscreen ? 1 : 0\n"),
    ("modules/drawers/ContentWindow.qml",
     "            fullscreen: root.hasFullscreen\n            Component.onCompleted: Visibilities.registerBar(root.screen, this)\n",
     "            fullscreen: root.hasFullscreen || SessionFlowIntro.barHidden // " + MARK + ": was root.hasFullscreen\n            Component.onCompleted: Visibilities.registerBar(root.screen, this)\n"),
    # Caelestia warms the Overview's wallpaper 2.5 s after start (an invisible draw of a big
    # picture, which stalls the screen for a moment): not while locked, where it landed on
    # the boot animation; once, right after the first unlock instead.
    ("modules/drawers/ContentWindow.qml",
     "        Timer {\n            running: true\n            interval: 2500\n            onTriggered: { overviewWallpaperLayer.warming = true; warmDone.start(); }\n",
     "        Timer {\n            running: !SessionFlowIntro.locked && !overviewWallpaperLayer.keepAlive // " + MARK + ": was true\n            interval: 2500\n            onTriggered: { overviewWallpaperLayer.warming = true; warmDone.start(); }\n"),
    ("modules/background/desktopicons/IconTile.qml",
     "    Component.onCompleted: appear = 1\n",
     "    Component.onCompleted: appear = 1\n    SessionFlowPop { item: root } // " + MARK + "\n"),
    ("modules/background/desktopicons/BigItem.qml",
     "    Component.onCompleted: appear = 1\n",
     "    Component.onCompleted: appear = 1\n    SessionFlowPop { item: root } // " + MARK + "\n"),
]
INTRO_FILES = [
    ("shell/SessionFlowIntro.qml", "services/SessionFlowIntro.qml"),
    ("shell/SessionFlowPop.qml", "modules/background/desktopicons/SessionFlowPop.qml"),
]
INTRO_MARKER = os.path.join(os.environ.get("XDG_RUNTIME_DIR") or "/tmp", MARK, "shell-intro")


def shell_file(shell_dir):
    return os.path.join(shell_dir, "modules", "session", "Content.qml")


def _apply_edits(shell_dir, edits):
    """All or nothing: every edit must be either applied already or apply cleanly."""
    texts = {}
    for rel, stock, ours in edits:
        path = os.path.join(shell_dir, rel)
        if path not in texts:
            with open(path, encoding="utf-8") as f:
                texts[path] = f.read()
        text = texts[path]
        if ours in text:
            continue
        if text.count(stock) != 1:
            return "FAILED: " + rel + " changed in this Caelestia version"
        texts[path] = text.replace(stock, ours)
    changed = False
    for path, text in texts.items():
        with open(path, encoding="utf-8") as f:
            if f.read() == text:
                continue
        write_atomic(path, text.encode("utf-8"))
        changed = True
    return "PATCHED" if changed else "OK"


def _revert_edits(shell_dir, edits):
    did = False
    for rel, stock, ours in edits:
        path = os.path.join(shell_dir, rel)
        try:
            with open(path, encoding="utf-8") as f:
                text = f.read()
        except OSError:
            continue
        if ours in text:
            write_atomic(path, text.replace(ours, stock).encode("utf-8"))
            did = True
    return did


def apply_shell(shell_dir):
    results = []
    results.append(_apply_edits(shell_dir, [("modules/session/Content.qml", LOGOUT_STOCK, LOGOUT_OURS)]))

    # The intro's own files first, so the edits never point at something missing.
    intro_changed = False
    for src, rel in INTRO_FILES:
        dst = os.path.join(shell_dir, rel)
        src = os.path.join(HERE, src)
        if not os.path.isfile(dst) or not filecmp.cmp(src, dst, shallow=False):
            with open(src, "rb") as f:
                write_atomic(dst, f.read())
            intro_changed = True
    intro = _apply_edits(shell_dir, INTRO_EDITS)
    if intro.startswith("FAILED"):
        # Leave the shell exactly as Caelestia made it rather than half done.
        _revert_edits(shell_dir, INTRO_EDITS)
        for _, rel in INTRO_FILES:
            try:
                os.remove(os.path.join(shell_dir, rel))
            except FileNotFoundError:
                pass
        results.append(intro)
    elif intro_changed:
        results.append("PATCHED")
    else:
        results.append(intro)

    for r in results:
        if r.startswith("FAILED"):
            return r
    return "PATCHED" if "PATCHED" in results else "OK"


def revert_shell(shell_dir):
    did = _revert_edits(shell_dir, [("modules/session/Content.qml", LOGOUT_STOCK, LOGOUT_OURS)])
    did = _revert_edits(shell_dir, INTRO_EDITS) or did
    for _, rel in INTRO_FILES:
        path = os.path.join(shell_dir, rel)
        if is_ours(path):
            os.remove(path)
            did = True
    try:
        os.remove(INTRO_MARKER)
    except FileNotFoundError:
        pass
    return "REVERTED" if did else "NOTHING"


DROPIN_DIR = os.path.expanduser("~/.config/systemd/user/caelestia-shell.service.d")
DROPIN = os.path.join(DROPIN_DIR, "caelestia-session-flow.conf")


def revert_systemd(_=None):
    if not os.path.exists(DROPIN):
        return "NOTHING"
    os.remove(DROPIN)
    try:
        os.rmdir(DROPIN_DIR)
    except OSError:
        pass
    import subprocess
    subprocess.run(["systemctl", "--user", "daemon-reload"], capture_output=True)
    return "REVERTED"


# Caelestia's shell unit waits for the whole Plasma session (graphical-session.target),
# which includes slow, unrelated services (PowerDevil probing monitors, the activity
# manager): ~2 s at boot. It only needs KWin and the session's environment, which
# plasma-core.target guarantees. Marked, revertible; re-applied on every shell start.
UNIT = os.path.expanduser("~/.config/systemd/user/caelestia-shell.service")
UNIT_STOCK = "After=graphical-session.target\n"
UNIT_OURS = ("# " + MARK + ": was After=graphical-session.target (start once Plasma's core is up)\n"
             "After=plasma-core.target\n")


def _daemon_reload():
    import subprocess
    subprocess.run(["systemctl", "--user", "daemon-reload"], capture_output=True)


def apply_unit(_=None):
    try:
        with open(UNIT, encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return "FAILED: Caelestia's shell unit was not found at " + UNIT
    if UNIT_OURS in text:
        return "OK"
    if text.count(UNIT_STOCK) != 1:
        return "FAILED: Caelestia's shell unit changed in this version"
    write_atomic(UNIT, text.replace(UNIT_STOCK, UNIT_OURS).encode("utf-8"))
    _daemon_reload()
    return "PATCHED"


def revert_unit(_=None):
    try:
        with open(UNIT, encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return "NOTHING"
    if UNIT_OURS not in text:
        return "NOTHING"
    write_atomic(UNIT, text.replace(UNIT_OURS, UNIT_STOCK).encode("utf-8"))
    _daemon_reload()
    return "REVERTED"


# Environment for the Plasma session (read by startplasma before KWin starts).
ENV_FILE = os.path.expanduser("~/.config/plasma-workspace/env/caelestia-session-flow.sh")
ENV_TEXT = """#!/bin/sh
# Written by Caelestia Session Flow. Delete this file to turn it off.
# Lets KWin find the session-flow effect, which keeps boot, lock and unlock free of
# black frames.
export QT_PLUGIN_PATH="$HOME/.local/lib/caelestia-session-flow/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
# PowerDevil (KDE power management) skips probing monitors over DDC/CI at login: it
# takes ~2 s at boot and Caelestia controls monitor brightness with its own ddcutil.
export POWERDEVIL_NO_DDCUTIL=1
"""


def apply_env(_=None):
    try:
        with open(ENV_FILE, encoding="utf-8") as f:
            if f.read() == ENV_TEXT:
                return "OK"
    except OSError:
        pass
    os.makedirs(os.path.dirname(ENV_FILE), exist_ok=True)
    write_atomic(ENV_FILE, ENV_TEXT.encode("utf-8"))
    return "PATCHED"


def revert_env(_=None):
    if not os.path.exists(ENV_FILE):
        return "NOTHING"
    os.remove(ENV_FILE)
    return "REVERTED"


# Caelestia's colour tool (caelestia-color) applies the Plasma colour scheme every time it
# runs, and the shell runs it on every start (it derives the scheme from the wallpaper
# again). It flips between two scheme names so that KDE always takes it, which makes KDE
# redraw the whole desktop, KWin included, even when the colours did not change: the
# screen freezes for ~0.3 s (at boot that was the middle of the logo animation). With
# this it is skipped when KDE already shows that very palette. Any real colour change is
# applied as before.
COLOR_TOOL = os.path.expanduser("~/.local/bin/caelestia-color")
COLOR_STOCK = ('    current="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme --default \'\' 2>/dev/null || true)"\n'
               '    if [[ "$current" == "Matugen" ]]; then\n')
COLOR_OURS = ('    current="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme --default \'\' 2>/dev/null || true)"\n'
              '    # ' + MARK + ': the palette KDE already shows is not applied again (KDE would redraw\n'
              '    # the whole desktop for nothing). "Matugen Alt" always holds the last one applied.\n'
              '    if [[ "$current" == "Matugen" || "$current" == "Matugen Alt" ]] &&\n'
              '        cmp -s "$scheme" "$DATA_HOME/color-schemes/Matugen Alt.colors"; then\n'
              '        return 0\n'
              '    fi\n'
              '    if [[ "$current" == "Matugen" ]]; then\n')


def _rewrite_keep_mode(path, text):
    mode = os.stat(path).st_mode & 0o7777
    d = os.path.dirname(path)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".csf-")
    with os.fdopen(fd, "wb") as f:
        f.write(text.encode("utf-8"))
    os.chmod(tmp, mode)
    os.replace(tmp, path)


def apply_color(_=None):
    try:
        with open(COLOR_TOOL, encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return "NOTHING"
    if COLOR_OURS in text:
        return "OK"
    if text.count(COLOR_STOCK) != 1:
        return "FAILED: caelestia-color changed in this Caelestia version"
    _rewrite_keep_mode(COLOR_TOOL, text.replace(COLOR_STOCK, COLOR_OURS))
    return "PATCHED"


def revert_color(_=None):
    try:
        with open(COLOR_TOOL, encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return "NOTHING"
    if COLOR_OURS not in text:
        return "NOTHING"
    _rewrite_keep_mode(COLOR_TOOL, text.replace(COLOR_OURS, COLOR_STOCK))
    return "REVERTED"


def main():
    actions = {"apply": apply, "revert": revert, "status": status,
               "apply-shell": apply_shell, "revert-shell": revert_shell,
               "revert-systemd": revert_systemd,
               "apply-unit": apply_unit, "revert-unit": revert_unit,
               "apply-env": apply_env, "revert-env": revert_env,
               "apply-color": apply_color, "revert-color": revert_color}
    if len(sys.argv) < 2 or sys.argv[1] not in actions:
        print(__doc__.strip())
        return 2
    if sys.argv[1].endswith("-shell") and len(sys.argv) < 3:
        print("FAILED: give the shell dir")
        return 2
    target = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_DIR
    try:
        print(actions[sys.argv[1]](target))
    except Exception as e:  # report, never leave a half-written LockScreen.qml
        print("FAILED: " + str(e))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
