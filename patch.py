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

Usage:
    patch.py apply  [lockscreen dir]   -> OK | PATCHED | FAILED: <reason>
    patch.py revert [lockscreen dir]   -> REVERTED | NOTHING
    patch.py status [lockscreen dir]   -> APPLIED | MISSING
    patch.py apply-shell  <shell dir>  -> OK | PATCHED | FAILED: <reason>
    patch.py revert-shell <shell dir>  -> REVERTED | NOTHING
    patch.py apply-systemd             -> OK | PATCHED   (shell waits for the boot logo)
    patch.py revert-systemd            -> REVERTED | NOTHING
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
    """Our QML for session-flow/: the lock screen plus the shared components."""
    files = {}
    for sub in ("shared", "lockscreen"):
        d = os.path.join(HERE, sub)
        for name in sorted(os.listdir(d)):
            if name.endswith(".qml") and name != "LockScreen.qml":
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


def shell_file(shell_dir):
    return os.path.join(shell_dir, "modules", "session", "Content.qml")


def apply_shell(shell_dir):
    path = shell_file(shell_dir)
    with open(path, encoding="utf-8") as f:
        text = f.read()
    if LOGOUT_OURS in text:
        return "OK"
    if text.count(LOGOUT_STOCK) != 1:
        return "FAILED: the Log out button changed in this Caelestia version"
    write_atomic(path, text.replace(LOGOUT_STOCK, LOGOUT_OURS).encode("utf-8"))
    return "PATCHED"


def revert_shell(shell_dir):
    path = shell_file(shell_dir)
    with open(path, encoding="utf-8") as f:
        text = f.read()
    if LOGOUT_OURS not in text:
        return "NOTHING"
    write_atomic(path, text.replace(LOGOUT_OURS, LOGOUT_STOCK).encode("utf-8"))
    return "REVERTED"


DROPIN_DIR = os.path.expanduser("~/.config/systemd/user/caelestia-shell.service.d")
DROPIN = os.path.join(DROPIN_DIR, "caelestia-session-flow.conf")


def dropin_text():
    return ("# Written by Caelestia Session Flow: at boot, start the shell only once the boot\n"
            "# logo's intro has finished (wait-for-intro.sh), so it can't make the logo stutter.\n"
            "[Service]\n"
            f"ExecStartPre=-/bin/sh {os.path.join(HERE, 'wait-for-intro.sh')}\n")


def apply_systemd(_=None):
    want = dropin_text()
    try:
        with open(DROPIN, encoding="utf-8") as f:
            if f.read() == want:
                return "OK"
    except OSError:
        pass
    os.makedirs(DROPIN_DIR, exist_ok=True)
    write_atomic(DROPIN, want.encode())
    import subprocess
    subprocess.run(["systemctl", "--user", "daemon-reload"], capture_output=True)
    return "PATCHED"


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


def main():
    actions = {"apply": apply, "revert": revert, "status": status,
               "apply-shell": apply_shell, "revert-shell": revert_shell,
               "apply-systemd": apply_systemd, "revert-systemd": revert_systemd}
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
