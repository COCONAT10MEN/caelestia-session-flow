pragma Singleton
// caelestia-session-flow:managed
// Installed into the shell by the Session Flow plugin
// (https://github.com/COCONAT10MEN/caelestia-session-flow) and removed by its revert.
//
// While the screen is locked, the frame, the bar and the desktop's icons and widgets are
// put away (behind the lock screen, so nobody sees it). After unlocking they come back
// in order, each with Caelestia's own animation: icons and widgets pop in, the frame
// grows in from the screen edges, then the bar extends out of the frame. A frame
// thickness of 0 means no frame: the bar then comes straight after the widgets.
//
// The lock state comes from the plugin's KWin effect, which rewrites a small file on
// every lock and unlock. Without that file nothing here ever changes anything.

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config

Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/caelestia-session-flow"

    // What the shell shows right now.
    property bool desktopShown: true
    property bool frameHidden: false
    property bool barHidden: false
    property bool locked: false

    // After unlock (ms). KWin fades the lock screen's last frame (just the wallpaper by
    // then) out over the first ~0.3 s, so the desktop starts coming in as that clears.
    // The steps are ~0.25 s apart so each one reads on its own (a widget's own fade-in
    // shows ~0.1 s after it is told to appear, so the widgets are told first and early).
    readonly property bool hasFrame: (GlobalConfig.border.thickness ?? 0) > 0
    readonly property int desktopAt: 40
    // Icons and widgets come in as a wave from the middle of the screen: the ones in
    // the corners start this much later.
    readonly property int waveSpread: 120
    readonly property int frameAt: 440
    readonly property int barAt: hasFrame ? 660 : 440

    function apply(state: string): void {
        if (state === "locked") {
            intro.stop();
            root.locked = true;
            root.desktopShown = false;
            root.frameHidden = true;
            root.barHidden = true;
        } else if (state.startsWith("unlocked")) {
            if (!root.locked)
                return;
            root.locked = false;
            intro.restart();
        }
    }

    ParallelAnimation {
        id: intro

        SequentialAnimation {
            PauseAnimation { duration: root.desktopAt }
            PropertyAction { target: root; property: "desktopShown"; value: true }
        }
        SequentialAnimation {
            PauseAnimation { duration: root.frameAt }
            PropertyAction { target: root; property: "frameHidden"; value: false }
        }
        SequentialAnimation {
            PauseAnimation { duration: root.barAt }
            PropertyAction { target: root; property: "barHidden"; value: false }
        }
    }

    FileView {
        path: root.dir + "/session-state"
        blockLoading: true
        watchChanges: true
        printErrors: false

        onFileChanged: reload()
        onLoaded: root.apply(text().trim())
    }

    // Tells the KWin effect that the shell brings its own frame and bar in after an
    // unlock, so it leaves them alone (and holds the app windows back until the frame).
    FileView {
        id: marker

        path: root.dir + "/shell-intro"
        printErrors: false
    }

    Component.onCompleted: marker.setText(String(Date.now()))
}
