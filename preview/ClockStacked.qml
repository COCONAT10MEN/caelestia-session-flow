// Caelestia's vertical desktop clock ("stacked" mode), ported from Caelestia KDE's
// shell/modules/background/DesktopClock.qml (GPL-3.0, (c) ladybug-me and the
// Caelestia contributors). Same layout, fonts, sizes and colours, with the
// Tokens/Colours singletons replaced by plain values so it runs on the lock screen.
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property real s: 1                       // stackedScale
    property string clockFont: "Rubik"       // appearance.font.clock
    property string sansFont: ""             // appearance.font.body.family ("" = what Caelestia gets)
    property color primary: "#ffb4a9"
    property color secondary: "#e7bdb6"
    property string hourText: "07"
    property string minuteText: "35"
    property string amPmText: "AM"
    property string dateText: "MON, NOV 23"

    readonly property alias hoursItem: hours
    readonly property alias minutesItem: minutes
    readonly property alias ampmItem: ampm
    readonly property alias pillItem: pill
    readonly property real pillTextPx: pillText.font.pixelSize

    // Caelestia point sizes: headline.medium 28, label.medium 12, label.large 14.
    function px(pt) { return pt * 96 / 72; }

    spacing: -8 * s

    Text {
        id: hours
        Layout.alignment: Qt.AlignHCenter
        text: root.hourText
        font.family: root.clockFont
        font.pixelSize: root.px(28 * 2.1 * root.s)
        font.weight: Font.Black
        color: root.primary
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 4 * root.s

        Text {
            id: minutes
            text: root.minuteText
            font.family: root.clockFont
            font.pixelSize: root.px(28 * 2.1 * root.s)
            font.weight: Font.Black
            color: root.secondary
        }

        Text {
            id: ampm
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 8 * root.s
            text: root.amPmText
            font.family: root.sansFont
            font.pixelSize: root.px(12 * root.s)
            font.weight: Font.Bold
            color: root.secondary
            opacity: 0.8
        }
    }

    Rectangle {
        id: pill
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 8 * root.s
        Layout.preferredHeight: pillText.implicitHeight + 4 * root.s * 1.6
        Layout.preferredWidth: pillText.implicitWidth + 12 * root.s * 1.8
        radius: height / 2
        color: Qt.alpha(root.primary, 0.14)
        border.width: 1
        border.color: Qt.alpha(root.primary, 0.25)

        Text {
            id: pillText
            anchors.centerIn: parent
            text: root.dateText
            font.family: root.sansFont
            font.pixelSize: root.px(14 * root.s)
            font.letterSpacing: 2
            font.weight: Font.Bold
            color: root.primary
        }
    }
}
