// SPDX-License-Identifier: MIT
// Preview v6: ghost logo while loading -> the logo animation fills it -> it rises and a
// Material 3 Expressive wavy progress ring does one lap -> into the lock screen.
// Login card follows the Caelestia SDDM "Minimalist V2" theme the user runs; the
// clocks are Caelestia's own desktop clock layouts (stacked on the lock screen,
// wide in the card). The wallpaper is the user's live video wallpaper.
// Everything is drawn in a 1920x1080 design space and scaled to the window.
import QtQuick
import QtQuick.Effects
import "../shared"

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
    property real ghostO: 0        // the faint hollow logo shown while loading
    property real rise: 0          // how far the logo has glided up (px)
    property real ringP: 0         // ring in (0..1)
    property real ringPop: 0       // ring out at the end (0..1)
    property real lap: 0           // the ring's single lap (0..1)
    readonly property real logoCy: 515 - rise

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
                y: root.logoCy - root.revealR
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
        // The ghost: the finished logo as a faint hollow outline, standing still while
        // the system loads (a still image cannot stutter).
        CaelestiaLogo {
            id: ghost
            ghost: true
            x: 960 - width / 2
            y: 540 - height / 2 - 25 - root.rise
            scale: 2.3
            opacity: root.ghostO
            visible: opacity > 0
            topColour: root.cPrimary
            bottomColour: root.cOnSurface
            badgeColour: root.cPrimary
        }

        // The real logo animation plays on top and fills the ghost in.
        CaelestiaLogo {
            id: logo
            speed: 1.4
            x: 960 - width / 2
            y: 540 - height / 2 - 25 - root.rise
            scale: 2.3 * (1 - root.logoGone)
            rotation: root.logoSpin
            opacity: 1 - root.logoGone * root.logoGone
            topColour: root.cPrimary
            bottomColour: root.cOnSurface
            badgeIconColour: root.cOnPrimary
            badgeStrokeColour: root.cSurface
        }

        // One lap of Material 3 Expressive's wavy progress ring under the risen logo.
        WavyProgressRing {
            id: ring
            width: 80; height: 80
            stroke: 6
            amplitude: 2.6
            wavelength: 24
            x: 960 - width / 2
            y: 760 - height / 2
            progress: root.lap
            colour: root.cPrimary
            trackColour: "#5d3f3b"
            opacity: root.ringP * (1 - root.ringPop)
            scale: (0.6 + 0.4 * root.ringP) * (1 + 0.25 * root.ringPop)
            visible: opacity > 0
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

            // Layout reference for Caelestia's compact clock (never drawn).
            ClockCompact {
                id: cardRef
                anchors.horizontalCenter: parent.horizontalCenter
                y: 78
                s: 1.4
                stackedPill: true
                opacity: 0
                clockFont: root.clockFont
                sansFont: root.caeSans
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 318
                go: root.morph > 0.55
                order: 1
                popScale: 0.4
                Item {
                    width: 208; height: 208
                    Image { id: face; anchors.fill: parent; source: root.avatar; fillMode: Image.PreserveAspectCrop; visible: false; layer.enabled: true }
                    Rectangle { id: faceMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
                    MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: faceMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
                }
            }

            CardBit {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 544
                go: root.morph > 0.55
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
                y: 616
                go: root.morph > 0.55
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
                y: 702
                go: root.morph > 0.55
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
                y: 798
                go: root.morph > 0.55
                order: 5
                Row {
                    spacing: 4
                    Text { text: "touch_app"; font.family: root.icons; font.pixelSize: 15; color: root.cOnSurfaceVariant }
                    Text { text: "Click to switch User and Session"; font.family: root.sans; font.pixelSize: 13; color: root.cOnSurfaceVariant }
                }
            }
        }

        // ---- The one clock: Caelestia's stacked clock, carried into the card
        //      where it becomes Caelestia's compact clock ----
        Item {
            id: clock
            anchors.fill: parent

            // Rects of each piece in both layouts (stage coordinates).
            property rect aH; property rect aM; property rect aAm; property rect aPill
            property rect bH; property rect bM; property rect bAm; property rect bColon; property rect bPill

            function rectIn(it) {
                const q = it.mapToItem(stage, 0, 0);
                return Qt.rect(q.x, q.y, it.width, it.height);
            }
            function rectInCard(it) {
                const q = it.mapToItem(card, 0, 0);
                return Qt.rect(card.x + q.x, card.y + q.y, it.width, it.height);
            }
            function cx(r) { return r.x + r.width / 2; }
            function cy(r) { return r.y + r.height / 2; }
            function measure(): void {
                aH = rectIn(idleRef.hoursItem);
                aM = rectIn(idleRef.minutesItem);
                aAm = rectIn(idleRef.ampmItem);
                aPill = rectIn(idleRef.pillItem);
                bH = rectInCard(cardRef.hoursItem);
                bM = rectInCard(cardRef.minutesItem);
                bAm = rectInCard(cardRef.ampmItem);
                bColon = rectInCard(cardRef.colonItem);
                bPill = rectInCard(cardRef.pillItem);
            }
            Component.onCompleted: Qt.callLater(measure)

            readonly property real bigPx: idleRef.hoursItem.font.pixelSize
            readonly property real cardDigitPx: cardRef.hoursItem.font.pixelSize
            readonly property real bigAmPx: idleRef.ampmItem.font.pixelSize
            readonly property real cardAmPx: cardRef.ampmItem.font.pixelSize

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
                cx: root.lerp(clock.cx(clock.aH), clock.cx(clock.bH), root.morph)
                cy: root.lerp(clock.cy(clock.aH), clock.cy(clock.bH), root.morph)
                s: root.lerp(1, clock.cardDigitPx / clock.bigPx, root.morph)
            }
            ClockPart {
                id: minutes
                text: "35"
                colour: root.cSecondary
                fontFamily: root.clockFont
                size: clock.bigPx
                weight: Math.round(root.lerp(Font.Black, Font.Bold, root.morph))
                cx: root.lerp(clock.cx(clock.aM), clock.cx(clock.bM), root.morph)
                cy: root.lerp(clock.cy(clock.aM), clock.cy(clock.bM), root.morph)
                s: root.lerp(1, clock.cardDigitPx / clock.bigPx, root.morph)
            }
            // AM: Caelestia uses bold under the stacked clock and medium in the compact one.
            ClockPart {
                id: ampm
                text: "AM"
                colour: root.cSecondary
                fontFamily: root.caeSans
                size: clock.bigAmPx
                stagger: 30
                opacity: 0.8 * (1 - root.morph)
                weight: Font.Bold
                cx: root.lerp(clock.cx(clock.aAm), clock.cx(clock.bAm), root.morph)
                cy: root.lerp(clock.cy(clock.aAm), clock.cy(clock.bAm), root.morph)
                s: root.lerp(1, clock.cardAmPx / clock.bigAmPx, root.morph)
            }
            ClockPart {
                id: ampmCard
                text: "AM"
                colour: root.cSecondary
                fontFamily: root.caeSans
                size: clock.cardAmPx
                opacity: 0.85 * root.morph
                weight: Font.Medium
                cx: root.lerp(clock.cx(clock.aAm), clock.cx(clock.bAm), root.morph)
                cy: root.lerp(clock.cy(clock.aAm), clock.cy(clock.bAm), root.morph)
                s: root.lerp(clock.bigAmPx / clock.cardAmPx, 1, root.morph)
            }

            // Colon pops in between hours and minutes in the card.
            Text {
                x: clock.bColon.x
                y: clock.bColon.y
                width: clock.bColon.width
                height: clock.bColon.height
                text: ":"
                font.family: root.clockFont
                font.pixelSize: clock.cardDigitPx
                color: root.cTertiary
                opacity: 0.8 * Math.min(1, root.wideP * 1.5)
                scale: 0.3 + 0.7 * root.wideP
            }

            // The date bubble: the same one under both clocks; it just moves and
            // resizes from under the big clock to under the card clock.
            Rectangle {
                id: pill
                readonly property real t: root.morph
                x: root.lerp(clock.aPill.x, clock.bPill.x, t)
                y: root.lerp(clock.aPill.y, clock.bPill.y, t)
                width: root.lerp(clock.aPill.width, clock.bPill.width, t)
                height: root.lerp(clock.aPill.height, clock.bPill.height, t)
                radius: height / 2
                color: Qt.alpha(root.cPrimary, 0.14)
                border.width: 1
                border.color: Qt.alpha(root.cPrimary, 0.25)
                opacity: root.pillP
                scale: 0.7 + 0.3 * root.pillP

                FlowText {
                    id: pillOld
                    anchors.centerIn: parent
                    text: "MON, NOV 23"
                    colour: root.cPrimary
                    stagger: 18
                    rise: 12
                    font.family: root.caeSans
                    font.pixelSize: root.lerp(idleRef.pillTextPx, cardRef.pillTextItem.font.pixelSize, pill.t)
                    font.letterSpacing: 2
                    font.weight: Font.Bold
                }
            }
        }
    }

    // ---- The whole sequence on one clock ----
    // Waits are shortened: the ghost really stands ~9 s (from when the monitor comes back
    // to when the system is quiet), the lap ~2-3 s (it follows the real loading steps).
    SequentialAnimation {
        running: true

        PauseAnimation { duration: 700 }       // boot menu gone, monitor switching
        NumberAnimation { target: root; property: "ghostO"; from: 0; to: 1; duration: 350; easing.type: Easing.OutCubic }
        PauseAnimation { duration: 2600 }      // loading (really ~9 s)

        // The logo animation fills the ghost in; the ghost fades once it is covered.
        ScriptAction { script: logo.play = true }
        ParallelAnimation {
            SequentialAnimation {
                PauseAnimation { duration: 700 }
                NumberAnimation { target: root; property: "ghostO"; to: 0; duration: 600; easing.type: Easing.InOutQuad }
            }
            SequentialAnimation {
                PauseAnimation { duration: 1150 }
                // It glides up to make room, and the ring arrives under it.
                ParallelAnimation {
                    NumberAnimation { target: root; property: "rise"; from: 0; to: 70; duration: 650; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    SequentialAnimation {
                        PauseAnimation { duration: 180 }
                        NumberAnimation { target: root; property: "ringP"; from: 0; to: 1; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
                    }
                }
            }
        }

        // One lap, in steps like real loading (each step eases in).
        NumberAnimation { target: root; property: "lap"; from: 0; to: 0.32; duration: 700; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "lap"; to: 0.68; duration: 1000; easing.type: Easing.InOutCubic }
        NumberAnimation { target: root; property: "lap"; to: 1.0; duration: 900; easing.type: Easing.InOutCubic }
        PauseAnimation { duration: 250 }       // a clean full circle for a moment

        // Done: the ring pops away, the logo winds back into its centre, the wallpaper
        // opens out of that point, Caelestia's clock grows there.
        ParallelAnimation {
            NumberAnimation { target: root; property: "ringPop"; from: 0; to: 1; duration: 300; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "logoSpin"; from: 0; to: -200; duration: 480; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "logoGone"; from: 0; to: 1; duration: 480; easing.type: Easing.InCubic }
            SequentialAnimation {
                PauseAnimation { duration: 260 }
                ParallelAnimation {
                    NumberAnimation { target: root; property: "revealR"; from: 0; to: 1500; duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                    NumberAnimation { target: root; property: "wallZoom"; from: 1.12; to: 1.0; duration: 1000; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: 400 }
                ScriptAction { script: hours.shown = true }
                PauseAnimation { duration: 110 }
                ScriptAction { script: minutes.shown = true }
                PauseAnimation { duration: 140 }
                ScriptAction { script: ampm.shown = true }
                PauseAnimation { duration: 60 }
                ParallelAnimation {
                    NumberAnimation { target: root; property: "pillP"; from: 0; to: 1; duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1] }
                    ScriptAction { script: pillOld.shown = true }
                }
                PauseAnimation { duration: 150 }
                NumberAnimation { target: prompt; property: "p"; from: 0; to: 1; duration: 450; easing.type: Easing.OutCubic }
            }
        }
        PauseAnimation { duration: 2000 }      // sitting on the lock screen
    }
}
