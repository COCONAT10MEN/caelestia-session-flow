// SPDX-License-Identifier: MIT
// Preview: Caelestia boot animation -> lock screen (idle clock) -> password card.
// Login screen look follows the Caelestia SDDM "Minimalist V2" theme the user runs.
// Everything is drawn in a 1920x1080 design space and scaled to the window.
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: root

    width: 1920
    height: 1080

    // Current Caelestia scheme on this machine.
    readonly property color cPrimary: "#ffb4a9"
    readonly property color cOnPrimary: "#561e17"
    readonly property color cSecondary: "#e7bdb6"
    readonly property color cSurface: "#1a1110"
    readonly property color cOnSurface: "#f1dedc"
    readonly property color cOnSurfaceVariant: "#d8c2be"
    readonly property color cSurfaceContainer: "#271d1c"

    readonly property string wallpaper: "file:///home/coconat10men/.cache/caelestia/wallpapers/147fd41789e2c5ef15dd799df9419f0f7a4f2a9e9d6bdd74dfb03f46c09d57d1/first_frame_hifi.png"
    readonly property string avatar: "file:///home/coconat10men/.face"

    // What the login screen renders with today.
    readonly property string sans: "Noto Sans"
    readonly property string icons: "Material Symbols Rounded"

    FontLoader {
        id: sansFlex
        source: "file:///home/coconat10men/.local/share/plasma/shells/caelestia.desktop/contents/fonts/GoogleSansFlex.ttf"
    }
    readonly property string titleFont: sansFlex.status === FontLoader.Ready ? sansFlex.font.family : sans

    // Animated state
    property real revealR: 0
    property real wallZoom: 1.12
    property real bgBlur: 0
    property real logoSpin: 0
    property real logoGone: 0      // 0 = logo at rest, 1 = wound back into the centre
    property real morph: 0         // 0 = big idle clock, 1 = clock sitting in the card
    property real cardP: 0
    property int typed: 0

    signal popCard()

    Item {
        id: stage

        width: 1920
        height: 1080
        scale: Math.min(root.width / 1920, root.height / 1080)
        transformOrigin: Item.TopLeft

        Rectangle { anchors.fill: parent; color: "black" }

        // Wallpaper (with the theme's 30% black overlay), opened from the centre.
        Item {
            id: wallLayer
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Image {
                anchors.fill: parent
                source: root.wallpaper
                fillMode: Image.PreserveAspectCrop
                scale: root.wallZoom
                smooth: true
            }
            Rectangle { anchors.fill: parent; color: "black"; opacity: 0.30 }
        }

        Item {
            id: revealMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                x: 960 - root.revealR
                y: 470 - root.revealR
                width: root.revealR * 2
                height: width
                radius: width / 2
                color: "white"
            }
        }

        // Blur first (on its own), then cut the reveal circle out of it.
        MultiEffect {
            id: softWall
            anchors.fill: parent
            source: wallLayer
            blurEnabled: true
            blur: root.bgBlur
            blurMax: 64
            blurMultiplier: 1
            autoPaddingEnabled: false
            visible: false
            layer.enabled: true
        }

        MultiEffect {
            anchors.fill: parent
            source: softWall
            maskEnabled: true
            maskSource: revealMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
            autoPaddingEnabled: false
            visible: root.revealR > 0
        }

        // ---- Boot ----
        FlowText {
            id: title
            anchors.horizontalCenter: parent.horizontalCenter
            y: 608
            text: "Caelestia KDE"
            colour: root.cOnSurface
            stagger: 40
            outDuration: 220
            rise: 22
            font.family: root.titleFont
            font.pixelSize: 58
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wdth": 110 })
        }

        CaelestiaLogo {
            id: logo
            x: 960 - width / 2
            y: 470 - height / 2
            scale: 2.3 * (1 - root.logoGone)
            rotation: root.logoSpin
            opacity: 1 - root.logoGone * root.logoGone
            topColour: root.cPrimary
            bottomColour: root.cOnSurface
            badgeIconColour: root.cOnPrimary
            badgeStrokeColour: root.cSurface
        }

        // ---- Lock screen: idle ----
        FlowText {
            id: date
            x: 40; y: 40
            text: "Monday, November 23"
            colour: "white"
            stagger: 16
            rise: 14
            font.family: root.sans
            font.pixelSize: 22
            font.weight: Font.Medium
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "black"; shadowBlur: 1.0; shadowOpacity: 0.9; shadowVerticalOffset: 3; autoPaddingEnabled: true }
        }

        Text {
            id: prompt
            property real p: 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: 1080 - 30 - height + (1 - p) * 16
            opacity: p
            text: "Press any key to login"
            font.family: root.sans
            font.pixelSize: 20
            font.italic: true
            color: root.cOnSurfaceVariant
        }

        // ---- Lock screen: password card ----
        Item {
            id: card
            x: 685; y: 115; width: 550; height: 850
            opacity: Math.min(1, root.cardP * 2)
            scale: 0.86 + 0.14 * root.cardP
            visible: root.cardP > 0

            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                radius: 77
                color: "black"
                opacity: 0.25
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 32 }
            }
            Rectangle {
                anchors.fill: parent
                radius: 75
                color: Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.80)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 16
                    radius: 59
                    color: Qt.rgba(root.cSurfaceContainer.r, root.cSurfaceContainer.g, root.cSurfaceContainer.b, 0.50)
                }
            }

            // Where the big clock lands (layout reference only, never drawn).
            Row {
                id: cardClockRef
                anchors.horizontalCenter: parent.horizontalCenter
                y: 64
                opacity: 0
                Text { id: refH; text: "07"; font.family: root.sans; font.pixelSize: 96; font.weight: Font.Bold }
                Text { id: refColon; text: ":"; font.family: root.sans; font.pixelSize: 96; font.weight: Font.Bold }
                Text { id: refM; text: "35"; font.family: root.sans; font.pixelSize: 96; font.weight: Font.Bold }
                Item { width: 8; height: 1 }
                Text { id: refAm; anchors.baseline: refM.baseline; text: "AM"; font.family: root.sans; font.pixelSize: 34; font.weight: Font.Bold }
            }

            CardBit {
                id: cardDate
                anchors.horizontalCenter: parent.horizontalCenter
                y: 200
                go: root.cardP > 0.02
                order: 0
                Text { text: "MONDAY • 23 NOV"; font.family: root.sans; font.pixelSize: 18; font.weight: Font.Bold; color: root.cOnSurfaceVariant }
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 243
                go: root.cardP > 0.02
                order: 1
                popScale: 0.4
                Item {
                    width: 236; height: 236
                    Image { id: face; anchors.fill: parent; source: root.avatar; fillMode: Image.PreserveAspectCrop; visible: false; layer.enabled: true }
                    Rectangle { id: faceMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: faceMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                }
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 500
                go: root.cardP > 0.02
                order: 2
                Row {
                    spacing: 12
                    Text { text: "coconat10men"; font.family: root.sans; font.pixelSize: 22; color: root.cPrimary }
                    Text { text: "|"; font.family: root.sans; font.pixelSize: 22; color: root.cSecondary }
                    Text { text: "Plasma (Wayland)"; font.family: root.sans; font.pixelSize: 22; color: root.cPrimary }
                }
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 561
                go: root.cardP > 0.02
                order: 3
                Rectangle {
                    width: 300; height: 48; radius: 24
                    color: Qt.rgba(root.cSurfaceContainer.r, root.cSurfaceContainer.g, root.cSurfaceContainer.b, 0.85)
                    Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "lock"; font.family: root.icons; font.pixelSize: 20; color: root.cOnSurfaceVariant }
                    Text {
                        anchors.centerIn: parent
                        visible: root.typed === 0
                        text: "Enter your password"
                        font.family: root.sans; font.pixelSize: 18; color: root.cOnSurfaceVariant
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Repeater {
                            model: root.typed
                            Rectangle {
                                width: 10; height: 10; radius: 5; color: root.cOnSurface
                                scale: 0
                                NumberAnimation on scale { from: 0; to: 1; duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] }
                            }
                        }
                    }
                    Rectangle {
                        x: parent.width - width - 6; anchors.verticalCenter: parent.verticalCenter
                        width: 36; height: 36; radius: 18
                        color: root.typed > 0 ? root.cPrimary : Qt.rgba(1, 1, 1, 0.08)
                        Behavior on color { ColorAnimation { duration: 200 } }
                        Text { anchors.centerIn: parent; text: "arrow_forward"; font.family: root.icons; font.pixelSize: 20; color: root.typed > 0 ? root.cOnPrimary : root.cOnSurface }
                    }
                }
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 639
                go: root.cardP > 0.02
                order: 4
                Row {
                    spacing: 20
                    Repeater {
                        model: ["power_settings_new", "restart_alt"]
                        Rectangle {
                            required property var modelData
                            width: 70; height: 70; radius: 35
                            color: Qt.rgba(root.cSurface.r, root.cSurface.g, root.cSurface.b, 0.85)
                            Text { anchors.centerIn: parent; text: modelData; font.family: root.icons; font.pixelSize: 30; color: root.cOnSurface }
                        }
                    }
                }
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 788
                go: root.cardP > 0.02
                order: 5
                Row {
                    spacing: 4
                    Text { text: "touch_app"; font.family: root.icons; font.pixelSize: 15; color: root.cOnSurfaceVariant }
                    Text { text: "Click to switch User and Session"; font.family: root.sans; font.pixelSize: 13; color: root.cOnSurfaceVariant }
                }
            }
        }

        // ---- The one clock: born from the logo, then carried into the card ----
        Item {
            id: clock
            anchors.fill: parent

            // Big idle positions (the theme's centred stacked clock).
            readonly property point bigH: Qt.point(960, 440)
            readonly property point bigAm: Qt.point(960, 541)
            readonly property point bigM: Qt.point(960, 641)
            // Card positions, read from the reference row.
            property point smallH
            property point smallAm
            property point smallM
            property point smallColon

            function measure(): void {
                // Measured in the card's own (unscaled) space, so the target is where
                // the text sits once the card has fully opened.
                const c = (it) => {
                    const q = it.mapToItem(card, it.width / 2, it.height / 2);
                    return Qt.point(card.x + q.x, card.y + q.y);
                };
                smallH = c(refH);
                smallM = c(refM);
                smallAm = c(refAm);
                smallColon = c(refColon);
            }

            function lerp(a, b, t) { return a + (b - a) * t; }

            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true; shadowColor: "black"; shadowBlur: 1.0
                shadowOpacity: 0.9 * (1 - root.morph * 0.85); shadowVerticalOffset: 5; autoPaddingEnabled: true
            }

            ClockPart {
                id: hours
                text: "07"
                colour: root.cPrimary
                size: 150
                cx: clock.lerp(clock.bigH.x, clock.smallH.x, root.morph)
                cy: clock.lerp(clock.bigH.y, clock.smallH.y, root.morph)
                s: clock.lerp(1, 96 / 150, root.morph)
                fontFamily: root.sans
            }
            ClockPart {
                id: ampm
                text: "AM"
                colour: root.cOnSurfaceVariant
                size: 24
                cx: clock.lerp(clock.bigAm.x, clock.smallAm.x, root.morph)
                cy: clock.lerp(clock.bigAm.y, clock.smallAm.y, root.morph)
                s: clock.lerp(1, 34 / 24, root.morph)
                fontFamily: root.sans
                stagger: 30
            }
            ClockPart {
                id: minutes
                text: "35"
                colour: root.cOnSurface
                size: 150
                cx: clock.lerp(clock.bigM.x, clock.smallM.x, root.morph)
                cy: clock.lerp(clock.bigM.y, clock.smallM.y, root.morph)
                s: clock.lerp(1, 96 / 150, root.morph)
                fontFamily: root.sans
            }
            Text {
                x: clock.smallColon.x - width / 2
                y: clock.smallColon.y - height / 2
                text: ":"
                font.family: root.sans; font.pixelSize: 96; font.weight: Font.Bold
                color: root.cOnSurface
                opacity: Math.max(0, (root.morph - 0.75) * 4)
                scale: 0.6 + 0.4 * opacity
            }
        }
    }

    // ---- The whole sequence on one clock ----
    SequentialAnimation {
        running: true

        // Boot: Caelestia's own logo intro, then the title writes itself in.
        PauseAnimation { duration: 300 }
        ScriptAction { script: logo.play = true }
        PauseAnimation { duration: 1250 }
        ScriptAction { script: title.shown = true }
        PauseAnimation { duration: 3200 }   // stars float while the system finishes loading

        // Boot -> lock screen: the logo winds back into the centre and the
        // wallpaper opens out of that same point; the clock grows there.
        ParallelAnimation {
            ScriptAction { script: title.shown = false }
            NumberAnimation { target: root; property: "logoSpin"; from: 0; to: -200; duration: 650; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "logoGone"; from: 0; to: 1; duration: 650; easing.type: Easing.InCubic }
            SequentialAnimation {
                PauseAnimation { duration: 380 }
                ParallelAnimation {
                    NumberAnimation { target: root; property: "revealR"; from: 0; to: 1150; duration: 1100; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    NumberAnimation { target: root; property: "wallZoom"; from: 1.12; to: 1.0; duration: 1400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: 560 }
                ScriptAction { script: hours.shown = true }
                PauseAnimation { duration: 90 }
                ScriptAction { script: ampm.shown = true }
                PauseAnimation { duration: 90 }
                ScriptAction { script: minutes.shown = true }
                PauseAnimation { duration: 200 }
                ScriptAction { script: date.shown = true }
                PauseAnimation { duration: 250 }
                NumberAnimation { target: prompt; property: "p"; from: 0; to: 1; duration: 450; easing.type: Easing.OutCubic }
            }
        }

        PauseAnimation { duration: 1700 }   // sitting on the lock screen

        // A key is pressed: the background softens, the card opens around the
        // clock and the clock settles into its place at the top of the card.
        ScriptAction { script: clock.measure() }
        ParallelAnimation {
            NumberAnimation { target: prompt; property: "p"; to: 0; duration: 200; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "bgBlur"; from: 0; to: 0.5; duration: 450; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "morph"; from: 0; to: 1; duration: 750; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
            NumberAnimation { target: root; property: "cardP"; from: 0; to: 1; duration: 600; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
            SequentialAnimation {
                PauseAnimation { duration: 140 }
                ScriptAction { script: root.popCard() }
            }
        }

        // Typing the password.
        PauseAnimation { duration: 700 }
        ScriptAction { script: root.typed = 1 }
        PauseAnimation { duration: 150 }
        ScriptAction { script: root.typed = 2 }
        PauseAnimation { duration: 130 }
        ScriptAction { script: root.typed = 3 }
        PauseAnimation { duration: 160 }
        ScriptAction { script: root.typed = 4 }
        PauseAnimation { duration: 140 }
        ScriptAction { script: root.typed = 5 }
        PauseAnimation { duration: 140 }
        ScriptAction { script: root.typed = 6 }
        PauseAnimation { duration: 1200 }
    }
}
