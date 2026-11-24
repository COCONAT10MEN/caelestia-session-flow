// SPDX-License-Identifier: MIT
// The boot splash's pictures, on black: Caelestia's logo at rest in your Material You
// colours (shutdown/reboot), or with --ghost the boot ghost (the logo as a hollow grey
// outline). The boot splash, the KWin effect and the lock screen all show exactly this
// ghost while the system loads. --crop renders only the 340x300 picture around the
// screen centre that the boot splash and KWin place there.
// Rendered with tools/qmlrender (env QML_XHR_ALLOW_FILE_READ=1, CSF_HOME=$HOME).
import QtQuick
import "../shared"

Item {
    id: root

    width: crop ? 340 : 1920
    height: crop ? 300 : 1080

    property color cPrimary: "#ffb4a9"
    property color cOnPrimary: "#561e17"
    property color cSurface: "#1a1110"
    property color cOnSurface: "#f1dedc"
    // Intro mode: play Caelestia's logo intro and write the title in (boot splash frames).
    property bool intro: Qt.application.arguments.indexOf("--intro") >= 0
    property bool ghost: Qt.application.arguments.indexOf("--ghost") >= 0
    property bool crop: Qt.application.arguments.indexOf("--crop") >= 0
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
        readonly property real k: root.crop ? 1 : Math.min(root.width / 1920, root.height / 1080)
        width: 1920
        height: 1080
        x: root.crop ? -790 : (root.width - 1920 * k) / 2
        y: root.crop ? -390 : (root.height - 1080 * k) / 2
        scale: k
        transformOrigin: Item.TopLeft

        CaelestiaLogo {
            id: logo
            atRest: !root.intro
            ghost: root.ghost
            // Centred on what you see (the badge hangs off the bottom right of the
            // logo's box), measured from a render: see tools/measure-logo-centre.
            x: 960 - width / 2 + root.logoDx
            y: 540 - height / 2 + root.logoDy
            scale: 2.3
            // The ghost is plain grey (same as the lock screen's); the logo is in your colours.
            topColour: root.ghost ? "#e6e4e4" : root.cPrimary
            bottomColour: root.ghost ? "#e6e4e4" : root.cOnSurface
            badgeColour: root.ghost ? "#e6e4e4" : root.cPrimary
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
