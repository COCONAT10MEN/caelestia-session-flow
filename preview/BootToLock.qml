// SPDX-License-Identifier: MIT
// Preview: Caelestia boot animation that turns itself into the lock screen.
// Everything is drawn in a 1920x1080 design space and scaled to the window.
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: root

    width: 1920
    height: 1080

    // Current Caelestia scheme (dynamic, dark) on this machine.
    readonly property color cPrimary: "#ffb4a9"
    readonly property color cOnPrimary: "#561e17"
    readonly property color cPrimaryContainer: "#73342b"
    readonly property color cSurface: "#1a1110"
    readonly property color cOnSurface: "#f1dedc"
    readonly property color cOnSurfaceVariant: "#d8c2be"
    readonly property color cSurfaceContainer: "#271d1c"
    readonly property color cSecondary: "#e7bdb6"

    readonly property string wallpaper: "file:///home/coconat10men/.cache/caelestia/wallpapers/147fd41789e2c5ef15dd799df9419f0f7a4f2a9e9d6bdd74dfb03f46c09d57d1/first_frame_hifi.png"
    readonly property string avatar: "file:///home/coconat10men/.face"

    FontLoader {
        id: sansFlex
        source: "file:///home/coconat10men/.local/share/plasma/shells/caelestia.desktop/contents/lockscreen/../fonts/GoogleSansFlex.ttf"
    }
    readonly property string sans: sansFlex.status === FontLoader.Ready ? sansFlex.font.family : "Rubik"
    readonly property string icons: "Material Symbols Rounded"

    // Lock screen geometry (same proportions as Caelestia's lock: 0.7 x height, 16:9).
    readonly property rect panel: Qt.rect(288, 162, 1344, 756)

    // Animated state.
    property real panelW: 0
    property real panelH: 0
    property real panelShape: 0
    property real revealR: 0
    property real logoX: 960
    property real logoY: 455
    property real logoS: 2.3

    Item {
        id: stage

        width: 1920
        height: 1080
        scale: Math.min(root.width / 1920, root.height / 1080)
        transformOrigin: Item.TopLeft

        Rectangle {
            anchors.fill: parent
            color: "black"
        }

        Image {
            id: wall
            anchors.fill: parent
            source: root.wallpaper
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            smooth: true
            visible: false
            layer.enabled: true
        }

        // The wallpaper opening up around the logo.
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

        MultiEffect {
            anchors.fill: parent
            source: wall
            maskEnabled: true
            maskSource: revealMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
            visible: root.revealR > 0
        }

        // The frosted lock panel, grown out from behind the logo.
        Item {
            id: panelMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle {
                id: panelRect
                x: 960 - root.panelW / 2
                y: 540 - root.panelH / 2
                width: root.panelW
                height: root.panelH
                radius: Math.min(width, height) / 2 * (1 - root.panelShape) + 42 * root.panelShape
                color: "white"
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: wall
            blurEnabled: true
            blur: 1.0
            blurMax: 64
            maskEnabled: true
            maskSource: panelMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
            visible: root.panelW > 1
        }

        Rectangle {
            x: panelRect.x
            y: panelRect.y
            width: panelRect.width
            height: panelRect.height
            radius: panelRect.radius
            color: Qt.rgba(0.102, 0.067, 0.063, 0.45)
            visible: root.panelW > 1
        }

        // Left column
        Card {
            id: weather
            x: 304; y: 178; width: 440; height: 150
            tint: root.cSurfaceContainer
            Text { x: 28; anchors.verticalCenter: parent.verticalCenter; text: "partly_cloudy_day"; font.family: root.icons; font.pixelSize: 72; color: root.cPrimary }
            Column {
                x: 124; anchors.verticalCenter: parent.verticalCenter
                Text { text: "14°C"; font.family: root.sans; font.pixelSize: 46; font.weight: Font.DemiBold; color: root.cOnSurface }
                Text { text: "Partly cloudy"; font.family: root.sans; font.pixelSize: 19; color: root.cOnSurfaceVariant }
            }
        }

        Card {
            id: fetch
            x: 304; y: 344; width: 440; height: 250
            tint: root.cSurfaceContainer
            Column {
                x: 192; anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Repeater {
                    model: [["OS", "CachyOS"], ["WM", "KDE Plasma"], ["USER", "coconat10men"], ["UP", "2 mins"]]
                    Row {
                        required property var modelData
                        spacing: 12
                        Text { width: 58; text: modelData[0]; font.family: root.sans; font.pixelSize: 19; font.weight: Font.DemiBold; color: root.cPrimary }
                        Text { text: modelData[1]; font.family: root.sans; font.pixelSize: 19; color: root.cOnSurface }
                    }
                }
            }
        }

        Card {
            id: media
            x: 304; y: 610; width: 440; height: 292
            tint: root.cSurfaceContainer
            Rectangle {
                x: 28; y: 28; width: 118; height: 118; radius: 22
                color: root.cPrimaryContainer
                Text { anchors.centerIn: parent; text: "music_note"; font.family: root.icons; font.pixelSize: 56; color: root.cPrimary }
            }
            Column {
                x: 168; y: 48; spacing: 6
                Text { text: "Nothing playing"; font.family: root.sans; font.pixelSize: 24; font.weight: Font.DemiBold; color: root.cOnSurface }
                Text { text: "Play something to see it here"; font.family: root.sans; font.pixelSize: 17; color: root.cOnSurfaceVariant }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 186; spacing: 34
                Text { anchors.verticalCenter: parent.verticalCenter; text: "skip_previous"; font.family: root.icons; font.pixelSize: 40; color: root.cOnSurface }
                Rectangle {
                    width: 72; height: 72; radius: 36; color: root.cPrimary
                    Text { anchors.centerIn: parent; text: "play_arrow"; font.family: root.icons; font.pixelSize: 44; color: root.cOnPrimary }
                }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "skip_next"; font.family: root.icons; font.pixelSize: 40; color: root.cOnSurface }
            }
        }

        // Right column
        Card {
            id: resources
            x: 1176; y: 178; width: 440; height: 150
            tint: root.cSurfaceContainer
            Row {
                anchors.centerIn: parent
                spacing: 44
                Repeater {
                    model: [["memory", 0.07, "CPU"], ["memory_alt", 0.27, "RAM"], ["hard_drive", 0.46, "DISK"]]
                    Item {
                        required property var modelData
                        width: 92; height: 92
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: Qt.rgba(1, 1, 1, 0.12); strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 46; centerY: 46; radiusX: 40; radiusY: 40; startAngle: 135; sweepAngle: 270 }
                            }
                            ShapePath {
                                strokeColor: root.cPrimary; strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc { centerX: 46; centerY: 46; radiusX: 40; radiusY: 40; startAngle: 135; sweepAngle: 270 * Math.max(0.04, modelData[1]) * resources.p }
                            }
                        }
                        Text { anchors.centerIn: parent; text: modelData[0]; font.family: root.icons; font.pixelSize: 30; color: root.cOnSurface }
                    }
                }
            }
        }

        Card {
            id: notifs
            x: 1176; y: 344; width: 440; height: 558
            tint: root.cSurfaceContainer
            Text { x: 28; y: 26; text: "Notifications"; font.family: root.sans; font.pixelSize: 24; font.weight: Font.DemiBold; color: root.cOnSurface }
            Rectangle {
                x: parent.width - 28 - width; y: 26; width: 36; height: 30; radius: 15; color: root.cPrimary
                Text { anchors.centerIn: parent; text: "3"; font.family: root.sans; font.pixelSize: 17; font.weight: Font.DemiBold; color: root.cOnPrimary }
            }
            Column {
                x: 16; y: 82; width: parent.width - 32; spacing: 12
                Repeater {
                    model: [["system_update", "Updates", "Your system is up to date"], ["mail", "Mail", "2 new messages"], ["event", "Calendar", "Nothing planned today"]]
                    Rectangle {
                        required property var modelData
                        width: parent.width; height: 96; radius: 20
                        color: Qt.rgba(1, 1, 1, 0.05)
                        Rectangle {
                            x: 16; anchors.verticalCenter: parent.verticalCenter; width: 52; height: 52; radius: 26; color: root.cPrimaryContainer
                            Text { anchors.centerIn: parent; text: modelData[0]; font.family: root.icons; font.pixelSize: 28; color: root.cPrimary }
                        }
                        Column {
                            x: 84; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                            Text { text: modelData[1]; font.family: root.sans; font.pixelSize: 19; font.weight: Font.DemiBold; color: root.cOnSurface }
                            Text { text: modelData[2]; font.family: root.sans; font.pixelSize: 16; color: root.cOnSurfaceVariant }
                        }
                    }
                }
            }
        }

        // Centre column
        FlowText {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: 190
            text: "07:26"
            colour: root.cOnSurface
            accent: root.cPrimary
            accentCount: 2
            stagger: 55
            rise: 40
            font.family: root.sans
            font.pixelSize: 150
            font.weight: Font.DemiBold
        }

        FlowText {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            y: 372
            text: "MONDAY  ·  23 NOV"
            colour: root.cOnSurfaceVariant
            stagger: 18
            rise: 16
            font.family: root.sans
            font.pixelSize: 22
            font.letterSpacing: 4
            font.weight: Font.Medium
        }

        Item {
            id: avatarItem
            property real p: 0
            x: 960 - 85; y: 432; width: 170; height: 170
            opacity: Math.min(1, p * 1.5)
            scale: p
            Rectangle { anchors.fill: parent; anchors.margins: -5; radius: width / 2; color: root.cPrimary }
            Image {
                id: face
                anchors.fill: parent
                source: root.avatar
                fillMode: Image.PreserveAspectCrop
                visible: false
                layer.enabled: true
            }
            Rectangle { id: faceMask; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true }
            MultiEffect { anchors.fill: parent; source: face; maskEnabled: true; maskSource: faceMask; maskThresholdMin: 0.5; maskSpreadAtMin: 1.0 }
            NumberAnimation on p { id: avatarAnim; running: false; from: 0; to: 1; duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.39, 1.29, 0.35, 0.98, 1, 1] }
        }

        Card {
            id: greeting
            x: 960 - width / 2; y: 640; width: 270; height: 50; radius: 25
            tint: root.cSurfaceContainer
            Row {
                anchors.centerIn: parent; spacing: 10
                Text { anchors.verticalCenter: parent.verticalCenter; text: "sunny"; font.family: root.icons; font.pixelSize: 26; color: root.cPrimary }
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Good morning"; font.family: root.sans; font.pixelSize: 20; font.weight: Font.Medium; color: root.cOnSurface }
            }
        }

        Card {
            id: password
            x: 960 - width / 2; y: 712; width: 360; height: 64; radius: 32
            tint: "#3a2e2c"
            Text { x: 28; anchors.verticalCenter: parent.verticalCenter; text: "Password"; font.family: root.sans; font.pixelSize: 20; color: root.cOnSurfaceVariant }
            Rectangle {
                x: parent.width - width - 8; anchors.verticalCenter: parent.verticalCenter; width: 48; height: 48; radius: 24; color: root.cPrimary
                Text { anchors.centerIn: parent; text: "arrow_forward"; font.family: root.icons; font.pixelSize: 28; color: root.cOnPrimary }
            }
        }

        Row {
            id: power
            anchors.horizontalCenter: parent.horizontalCenter
            y: 812
            spacing: 18
            Repeater {
                model: ["bedtime", "restart_alt", "power_settings_new"]
                Card {
                    id: pb
                    required property var modelData
                    required property int index
                    width: 58; height: 58; radius: 29
                    tint: root.cSurfaceContainer
                    Text { anchors.centerIn: parent; text: pb.modelData; font.family: root.icons; font.pixelSize: 28; color: root.cOnSurface }
                    Connections {
                        target: root
                        function onPowerPop() { popDelay.restart(); }
                    }
                    SequentialAnimation {
                        id: popDelay
                        PauseAnimation { duration: pb.index * 70 }
                        ScriptAction { script: pb.pop() }
                    }
                }
            }
        }

        // Title under the logo while booting.
        FlowText {
            id: title
            anchors.horizontalCenter: parent.horizontalCenter
            y: 612
            text: "Caelestia KDE"
            colour: root.cOnSurface
            stagger: 40
            outDuration: 240
            font.family: root.sans
            font.pixelSize: 58
            font.weight: Font.DemiBold
            font.variableAxes: ({ "wdth": 110 })
        }

        // The logo itself, flying into the fetch card's logo slot.
        CaelestiaLogo {
            id: logo
            x: root.logoX - width / 2
            y: root.logoY - height / 2
            scale: root.logoS
            topColour: root.cPrimary
            bottomColour: root.cOnSurface
            badgeIconColour: root.cOnPrimary
            badgeStrokeColour: root.cSurface
        }
    }

    signal powerPop()

    // The whole sequence on one clock.
    SequentialAnimation {
        running: true

        PauseAnimation { duration: 300 }
        ScriptAction { script: logo.play = true }
        PauseAnimation { duration: 1250 }
        ScriptAction { script: title.shown = true }
        // Booting... (the stars keep floating until the lock screen is fully loaded)
        PauseAnimation { duration: 3200 }

        ParallelAnimation {
            ScriptAction { script: title.shown = false }

            // Panel grows out from behind the logo.
            NumberAnimation { target: root; property: "panelW"; from: 0; to: 1344; duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.39, 1.29, 0.35, 0.98, 1, 1] }
            NumberAnimation { target: root; property: "panelH"; from: 0; to: 756; duration: 780; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.39, 1.29, 0.35, 0.98, 1, 1] }
            NumberAnimation { target: root; property: "panelShape"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }

            // Wallpaper opens up around it.
            SequentialAnimation {
                PauseAnimation { duration: 220 }
                NumberAnimation { target: root; property: "revealR"; from: 0; to: 1150; duration: 1000; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1] }
            }

            // Logo flies into the fetch card, arcing up a little on the way.
            SequentialAnimation {
                PauseAnimation { duration: 120 }
                ParallelAnimation {
                    NumberAnimation { target: root; property: "logoX"; to: 396; duration: 1050; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
                    NumberAnimation { target: root; property: "logoS"; to: 1.0; duration: 1050; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.0, 0.0, 1.0, 1, 1] }
                    SequentialAnimation {
                        NumberAnimation { target: root; property: "logoY"; to: 400; duration: 420; easing.type: Easing.OutQuad }
                        NumberAnimation { target: root; property: "logoY"; to: 469; duration: 630; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.39, 1.29, 0.35, 0.98, 1, 1] }
                    }
                }
            }

            // Cards and the centre column settle in, inside out.
            SequentialAnimation {
                PauseAnimation { duration: 430 }
                ScriptAction { script: clock.shown = true }
                PauseAnimation { duration: 120 }
                ScriptAction { script: date.shown = true }
            }
            SequentialAnimation {
                PauseAnimation { duration: 480 }
                ScriptAction { script: fetch.pop() }
                PauseAnimation { duration: 70 }
                ScriptAction { script: weather.pop() }
                ScriptAction { script: resources.pop() }
                PauseAnimation { duration: 70 }
                ScriptAction { script: avatarAnim.start() }
                PauseAnimation { duration: 70 }
                ScriptAction { script: media.pop() }
                ScriptAction { script: notifs.pop() }
                PauseAnimation { duration: 70 }
                ScriptAction { script: greeting.pop() }
                PauseAnimation { duration: 70 }
                ScriptAction { script: password.pop() }
                PauseAnimation { duration: 70 }
                ScriptAction { script: root.powerPop() }
            }
        }
    }
}
