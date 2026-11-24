import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia

// Session Flow: keeps the session-flow lock screen in Caelestia's lock screen, turns
// the session menu's Log out into "lock", and keeps the boot frame in the current
// colours. Runs on every shell start; everything it changes is put back by
// `patch.py revert` + `patch.py revert-shell` (see the README).
Scope {
    id: root

    readonly property string pluginDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "")).replace(/\/$/, "")

    function restartShell(): void {
        Quickshell.execDetached(["sh", root.pluginDir + "/restart-shell.sh", Quickshell.shellPath("shell.qml")]);
    }

    function report(what: string, output: string): void {
        const result = output.trim();
        if (result.startsWith("FAILED"))
            Toaster.toast(qsTr("Session Flow"), qsTr("Could not set up the %1: %2").arg(what).arg(result.slice(8)), "warning");
        else
            console.info("[session-flow] " + what + ": " + result);
    }

    // The lock screen (no restart needed: it is read each time the screen locks).
    Process {
        running: true
        command: ["python3", "-I", root.pluginDir + "/patch.py", "apply"]
        stdout: StdioCollector { onStreamFinished: root.report("lock screen", text) }
    }

    // Log out -> lock. Needs one shell restart the first time (and after updates).
    Process {
        running: true
        command: ["python3", "-I", root.pluginDir + "/patch.py", "apply-shell", Quickshell.shellDir]
        stdout: StdioCollector {
            onStreamFinished: {
                root.report("Log out button", text);
                if (text.trim() === "PATCHED")
                    root.restartShell();
            }
        }
    }

    // Older versions made the shell wait for the boot logo (a systemd drop-in). The logo
    // now waits for the shell instead, so the shell starts right away: take that out.
    Process {
        running: true
        command: ["python3", "-I", root.pluginDir + "/patch.py", "revert-systemd"]
        stdout: StdioCollector { onStreamFinished: root.report("boot start order", text) }
    }

    // Faster boot: the shell starts as soon as Plasma's core is up instead of after the
    // whole session, and the session environment skips PowerDevil's slow monitor probe.
    // Both take effect at the next login.
    Process {
        running: true
        command: ["python3", "-I", root.pluginDir + "/patch.py", "apply-unit"]
        stdout: StdioCollector { onStreamFinished: root.report("shell start order", text) }
    }
    Process {
        running: true
        command: ["python3", "-I", root.pluginDir + "/patch.py", "apply-env"]
        stdout: StdioCollector { onStreamFinished: root.report("session environment", text) }
    }

    // "Lock on start" is only for the boot login (the system part turns it on just
    // before KDE starts). KWin has read it by now, so turn it off again.
    Process {
        running: true
        command: ["kwriteconfig6", "--file", "kscreenlockerrc", "--group", "Daemon", "--key", "LockOnStart", "--delete"]
    }

    // Tell the boot lock screen the shell is up (its logo intro waits for that) and, once
    // things are quiet, that the desktop has loaded (the lock screen opens up then).
    Process {
        running: true
        command: ["sh", root.pluginDir + "/desktop-ready.sh"]
    }
}
