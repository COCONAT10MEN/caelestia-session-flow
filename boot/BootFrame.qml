// SPDX-License-Identifier: MIT
// The boot splash's last frame: Caelestia's logo at rest with "Caelestia KDE" under it,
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

        FlowText {
            id: title
            anchors.horizontalCenter: parent.horizontalCenter
            y: 608
            text: "Caelestia KDE"
            colour: root.cOnSurface
            startShown: !root.intro
            shown: !root.intro
            stagger: 40
            rise: 22
            font.family: sansFlex.status === FontLoader.Ready ? sansFlex.font.family : "Noto Sans"
            font.pixelSize: 58
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wdth": 110 })
        }

        CaelestiaLogo {
            id: logo
            atRest: !root.intro
            x: 960 - width / 2
            y: 470 - height / 2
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
        PauseAnimation { duration: 1250 }
        ScriptAction { script: title.shown = true }
    }
}
