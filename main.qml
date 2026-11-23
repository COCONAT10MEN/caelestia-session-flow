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

    // "Lock on start" is only for the boot login (the system part turns it on just
    // before KDE starts). KWin has read it by now, so turn it off again.
    Process {
        running: true
        command: ["kwriteconfig6", "--file", "kscreenlockerrc", "--group", "Daemon", "--key", "LockOnStart", "--delete"]
    }

    // The desktop is loaded: let the boot lock screen open (it holds the logo until now,
    // so nothing animates while the session is still loading behind it).
    Timer {
        running: true
        interval: 1500
        onTriggered: Quickshell.execDetached(["sh", "-c", "d=\"${XDG_RUNTIME_DIR:-/tmp}/caelestia-session-flow\"; mkdir -p \"$d\" && touch \"$d/desktop-ready\""])
    }

    // Boot frame: redraw when the colour scheme changes (no polling, a file watch).
    Process {
        id: renderFrame
        command: ["sh", root.pluginDir + "/render-boot-frame.sh"]
    }
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/caelestia/scheme.json"
        watchChanges: true
        printErrors: false
        onFileChanged: if (!renderFrame.running) renderFrame.running = true
        onLoaded: if (!renderFrame.running) renderFrame.running = true
    }
}
