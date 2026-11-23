// SPDX-License-Identifier: MIT
// Preview: Caelestia boot animation -> lock screen -> password card.
// Login card follows the Caelestia SDDM "Minimalist V2" theme the user runs; the
// clocks are Caelestia's own desktop clock layouts (stacked on the lock screen,
// wide in the card). The wallpaper is the user's live video wallpaper.
// Everything is drawn in a 1920x1080 design space and scaled to the window.
import QtQuick
import QtQuick.Effects

Item {
    id: root

    width: 1920
    height: 1080

    // Current Caelestia scheme on this machine.
    readonly property color cPrimary: "#ffb4a9"
    readonly property color cOnPrimary: "#561e17"
    readonly property color cSecondary: "#e7bdb6"
    readonly property color cTertiary: "#dec38c"
    readonly property color cSurface: "#1a1110"
    readonly property color cOnSurface: "#f1dedc"
    readonly property color cOnSurfaceVariant: "#d8c2be"
    readonly property color cSurfaceContainer: "#271d1c"

    // Video wallpaper, pre-split into frames for this offline render (30 fps, 10 s loop).
    property string wallFrames: Qt.resolvedUrl("../out/wallframes/")
    readonly property string avatar: "file:///home/coconat10men/.face"

    readonly property string sans: "Noto Sans"            // the login card's text today
    readonly property string clockFont: "Rubik"           // Caelestia appearance.font.clock
    readonly property string caeSans: ""                  // Caelestia appearance.font.body ("" as in Caelestia)
    readonly property string icons: "Material Symbols Rounded"

    FontLoader {
        id: sansFlex
        source: "file:///home/coconat10men/.local/share/plasma/shells/caelestia.desktop/contents/fonts/GoogleSansFlex.ttf"
    }
    readonly property string titleFont: sansFlex.status === FontLoader.Ready ? sansFlex.font.family : sans

    // Animated state
    property real wallMs: 0
    readonly property int wallFrame: Math.floor(wallMs * 30 / 1000) % 300 + 1
    property real revealR: 0
    property real wallZoom: 1.12
    property real bgBlur: 0
    property real logoSpin: 0
    property real logoGone: 0      // 0 = logo at rest, 1 = wound back into the centre
    property real pillP: 0         // stacked clock's date pill
    property real morph: 0         // 0 = stacked clock on the lock screen, 1 = wide clock in the card
    property real wideP: 0         // colon, divider and date column of the wide clock
    property real cardP: 0
    property int typed: 0

    NumberAnimation on wallMs { from: 0; to: 600000; duration: 600000; running: true }

    function pad4(n) { return ("000" + n).slice(-4); }
    function lerp(a, b, t) { return a + (b - a) * t; }

    Item {
        id: stage

        width: 1920
        height: 1080
        scale: Math.min(root.width / 1920, root.height / 1080)
        transformOrigin: Item.TopLeft

        Rectangle { anchors.fill: parent; color: "black" }

        // Wallpaper (with the theme's 30% black overlay).
        Item {
            id: wallLayer
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Image {
                anchors.fill: parent
                source: root.wallFrames + root.pad4(root.wallFrame) + ".jpg"
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: false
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

        // ---- Lock screen ----
        // Layout reference for Caelestia's stacked clock (never drawn).
        ClockStacked {
            id: idleRef
            anchors.centerIn: parent
            s: 2.0
            opacity: 0
            clockFont: root.clockFont
            sansFont: root.caeSans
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

        // ---- Password card ----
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

            // Layout reference for Caelestia's wide clock (never drawn).
            ClockWide {
                id: cardRef
                anchors.horizontalCenter: parent.horizontalCenter
                y: 64
                s: 0.92
                opacity: 0
                clockFont: root.clockFont
                sansFont: root.caeSans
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

        // ---- The one clock: Caelestia's stacked clock, carried into the card
        //      where it unfolds into Caelestia's wide clock ----
        Item {
            id: clock
            anchors.fill: parent

            // Centres of each piece in both layouts.
            property point aH; property point aM; property point aAm; property point aPill
            property point bH; property point bM; property point bAm; property point bColon
            property point bDiv; property point bMonth; property point bDay; property point bWeek
            property real bDivH: 0

            function centreIn(it) { return it.mapToItem(stage, it.width / 2, it.height / 2); }
            function centreInCard(it) {
                const q = it.mapToItem(card, it.width / 2, it.height / 2);
                return Qt.point(card.x + q.x, card.y + q.y);
            }
            function measure(): void {
                aH = centreIn(idleRef.hoursItem);
                aM = centreIn(idleRef.minutesItem);
                aAm = centreIn(idleRef.ampmItem);
                aPill = centreIn(idleRef.pillItem);
                bH = centreInCard(cardRef.hoursItem);
                bM = centreInCard(cardRef.minutesItem);
                bAm = centreInCard(cardRef.ampmItem);
                bColon = centreInCard(cardRef.colonItem);
                bDiv = centreInCard(cardRef.dividerItem);
                bDivH = cardRef.dividerItem.height;
                bMonth = centreInCard(cardRef.monthItem);
                bDay = centreInCard(cardRef.dayItem);
                bWeek = centreInCard(cardRef.weekdayItem);
            }
            Component.onCompleted: Qt.callLater(measure)

            readonly property real bigPx: idleRef.hoursItem.font.pixelSize
            readonly property real wideDigitPx: cardRef.hoursItem.font.pixelSize
            readonly property real bigAmPx: idleRef.ampmItem.font.pixelSize
            readonly property real wideAmPx: cardRef.ampmItem.font.pixelSize

            // Caelestia's desktop clock shadow (enabled, opacity 0.7, blur 0.4).
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true; shadowColor: "black"; shadowOpacity: 0.7; shadowBlur: 0.4
                autoPaddingEnabled: true
            }

            ClockPart {
                id: hours
                text: "07"
                colour: root.cPrimary
                fontFamily: root.clockFont
                size: clock.bigPx
                weight: Math.round(root.lerp(Font.Black, Font.Bold, root.morph))
                cx: root.lerp(clock.aH.x, clock.bH.x, root.morph)
                cy: root.lerp(clock.aH.y, clock.bH.y, root.morph)
                s: root.lerp(1, clock.wideDigitPx / clock.bigPx, root.morph)
            }
            ClockPart {
                id: minutes
                text: "35"
                colour: root.cSecondary
                fontFamily: root.clockFont
                size: clock.bigPx
                weight: Math.round(root.lerp(Font.Black, Font.Bold, root.morph))
                cx: root.lerp(clock.aM.x, clock.bM.x, root.morph)
                cy: root.lerp(clock.aM.y, clock.bM.y, root.morph)
                s: root.lerp(1, clock.wideDigitPx / clock.bigPx, root.morph)
            }
            ClockPart {
                id: ampm
                text: "AM"
                colour: root.cSecondary
                fontFamily: root.caeSans
                size: clock.bigAmPx
                stagger: 30
                opacity: 0.8 + 0.2 * root.morph
                weight: Font.Bold
                cx: root.lerp(clock.aAm.x, clock.bAm.x, root.morph)
                cy: root.lerp(clock.aAm.y, clock.bAm.y, root.morph)
                s: root.lerp(1, clock.wideAmPx / clock.bigAmPx, root.morph)
            }

            // Stacked clock's date pill; slides toward the date column and folds away.
            Rectangle {
                id: pill
                width: idleRef.pillItem.width
                height: idleRef.pillItem.height
                x: root.lerp(clock.aPill.x, clock.bDay.x, root.morph) - width / 2
                y: root.lerp(clock.aPill.y, clock.bDay.y, root.morph) - height / 2
                radius: height / 2
                color: Qt.alpha(root.cPrimary, 0.14)
                border.width: 1
                border.color: Qt.alpha(root.cPrimary, 0.25)
                opacity: root.pillP * Math.max(0, 1 - root.morph * 2.2)
                scale: (0.7 + 0.3 * root.pillP) * (1 - 0.5 * root.morph)
                Text {
                    anchors.centerIn: parent
                    text: "MON, NOV 23"
                    font.family: root.caeSans
                    font.pixelSize: 14 * 2.0 * 96 / 72
                    font.letterSpacing: 2
                    font.weight: Font.Bold
                    color: root.cPrimary
                }
            }

            // Wide clock's colon, divider and date column, unfolding in the card.
            Text {
                x: clock.bColon.x - width / 2
                y: clock.bColon.y - height / 2
                text: ":"
                font.family: root.clockFont
                font.pixelSize: clock.wideDigitPx
                color: root.cTertiary
                opacity: 0.8 * Math.min(1, root.wideP * 1.5)
                scale: 0.3 + 0.7 * root.wideP
            }
            Rectangle {
                x: clock.bDiv.x - width / 2
                y: clock.bDiv.y - height / 2
                width: 4 * 0.92
                height: clock.bDivH * root.wideP
                radius: width / 2
                color: root.cPrimary
                opacity: 0.7 * Math.min(1, root.wideP * 2)
            }
            FlowText {
                id: wMonth
                x: clock.bMonth.x - width / 2; y: clock.bMonth.y - height / 2
                text: "NOVEMBER"; colour: root.cSecondary; stagger: 22; rise: 10
                font.family: root.caeSans; font.pixelSize: 16 * 0.92 * 96 / 72; font.letterSpacing: 4; font.weight: Font.Bold
            }
            FlowText {
                id: wDay
                x: clock.bDay.x - width / 2; y: clock.bDay.y - height / 2
                text: "23"; colour: root.cPrimary; stagger: 40; rise: 14
                font.family: root.caeSans; font.pixelSize: 28 * 0.92 * 96 / 72; font.letterSpacing: 2; font.weight: Font.Medium
            }
            FlowText {
                id: wWeek
                x: clock.bWeek.x - width / 2; y: clock.bWeek.y - height / 2
                text: "Monday"; colour: root.cSecondary; stagger: 24; rise: 10
                opacity: 0.9
                font.family: root.caeSans; font.pixelSize: 16 * 0.92 * 96 / 72; font.letterSpacing: 2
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

        // Boot -> lock screen: the logo winds back into its centre, the wallpaper
        // opens out of that same point, and Caelestia's clock grows there.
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
                PauseAnimation { duration: 110 }
                ScriptAction { script: minutes.shown = true }
                PauseAnimation { duration: 140 }
                ScriptAction { script: ampm.shown = true }
                PauseAnimation { duration: 60 }
                NumberAnimation { target: root; property: "pillP"; from: 0; to: 1; duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
                PauseAnimation { duration: 150 }
                NumberAnimation { target: prompt; property: "p"; from: 0; to: 1; duration: 450; easing.type: Easing.OutCubic }
            }
        }

        PauseAnimation { duration: 1700 }   // sitting on the lock screen

        // A key is pressed: the background softens, the card opens around the
        // clock, the clock settles into the card and unfolds into the wide layout.
        ScriptAction { script: clock.measure() }
        ParallelAnimation {
            NumberAnimation { target: prompt; property: "p"; to: 0; duration: 200; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "bgBlur"; from: 0; to: 0.5; duration: 450; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "morph"; from: 0; to: 1; duration: 800; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
            NumberAnimation { target: root; property: "cardP"; from: 0; to: 1; duration: 600; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
            SequentialAnimation {
                PauseAnimation { duration: 420 }
                ParallelAnimation {
                    NumberAnimation { target: root; property: "wideP"; from: 0; to: 1; duration: 520; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
                    SequentialAnimation {
                        PauseAnimation { duration: 80 }
                        ScriptAction { script: wMonth.shown = true }
                        PauseAnimation { duration: 70 }
                        ScriptAction { script: wDay.shown = true }
                        PauseAnimation { duration: 70 }
                        ScriptAction { script: wWeek.shown = true }
                    }
                }
            }
        }

        // Typing the password.
        PauseAnimation { duration: 500 }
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
