// SPDX-License-Identifier: MIT
// The boot splash's last frame: Caelestia's logo at rest,
// on black, in the current scheme. The lock screen starts from exactly this picture,
// and the KWin effect holds it on screen while the lock screen loads.
// Rendered with tools/qmlrender (env QML_XHR_ALLOW_FILE_READ=1, CSF_HOME=$HOME).
import QtQuick
import "../shared"

Item {
    id: root

    width: 1920
    height: 1080

    property color cPrimary: "#ffb4a9"
    property color cOnPrimary: "#561e17"
    property color cSurface: "#1a1110"
    property color cOnSurface: "#f1dedc"
    // Intro mode: play Caelestia's logo intro and write the title in (boot splash frames).
    property bool intro: Qt.application.arguments.indexOf("--intro") >= 0
    property real logoDx: Number((Qt.application.arguments.find(a => a.startsWith("--dx=")) || "--dx=0").slice(5))
    property real logoDy: Number((Qt.application.arguments.find(a => a.startsWith("--dy=")) || "--dy=-25").slice(5))

    Component.onCompleted: {
        const xhr = new XMLHttpRequest();
        xhr.open("GET", "file://" + Qt.application.arguments.find(a => a.startsWith("--home=")).slice(7) + "/.local/state/caelestia/scheme.json", false);
        try {
            xhr.send();
            const d = JSON.parse(xhr.responseText);
            const c = d.colours || d;
            if (c.primary) cPrimary = "#" + c.primary;
            if (c.onPrimary) cOnPrimary = "#" + c.onPrimary;
            if (c.surface) cSurface = "#" + c.surface;
            if (c.onSurface) cOnSurface = "#" + c.onSurface;
        } catch (e) {}
    }

    FontLoader {
        id: sansFlex
        source: "file://" + Qt.application.arguments.find(a => a.startsWith("--home=")).slice(7) + "/.local/share/plasma/shells/caelestia.desktop/contents/fonts/GoogleSansFlex.ttf"
    }

    Rectangle { anchors.fill: parent; color: "black" }

    Item {
        id: stage
        readonly property real k: Math.min(root.width / 1920, root.height / 1080)
        width: 1920
        height: 1080
        x: (root.width - 1920 * k) / 2
        y: (root.height - 1080 * k) / 2
        scale: k
        transformOrigin: Item.TopLeft

        CaelestiaLogo {
            id: logo
            atRest: !root.intro
            // Centred on what you see (the badge hangs off the bottom right of the
            // logo's box), measured from a render: see tools/measure-logo-centre.
            x: 960 - width / 2 + root.logoDx
            y: 540 - height / 2 + root.logoDy
            scale: 2.3
            topColour: root.cPrimary
            bottomColour: root.cOnSurface
            badgeIconColour: root.cOnPrimary
            badgeStrokeColour: root.cSurface
        }
    }

    // Boot splash intro: same timing as the preview (logo at 0.3 s, title at 1.55 s).
    SequentialAnimation {
        running: root.intro
        PauseAnimation { duration: 300 }
        ScriptAction { script: logo.play = true }
    }
}
