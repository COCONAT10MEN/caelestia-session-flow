// Caelestia's compact desktop clock, ported from Caelestia KDE's
// shell/modules/background/DesktopClock.qml (GPL-3.0, (c) ladybug-me and the
// Caelestia contributors). Same layout, fonts, sizes and colours, with the
// Tokens/Colours singletons replaced by plain values so it runs on the lock screen.
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property real s: 1                       // compactScale
    property string clockFont: "Rubik"
    property string sansFont: ""
    property color primary: "#ffb4a9"
    property color secondary: "#e7bdb6"
    property color tertiary: "#dec38c"
    property string hourText: "07"
    property string minuteText: "35"
    property string amPmText: "AM"
    property string dateText: "Monday, November 23"
    // Use the stacked clock's date bubble ("MON, NOV 23") instead of Caelestia's
    // compact one, so the bubble carries over unchanged between the two clocks.
    property bool stackedPill: false

    readonly property alias hoursItem: hours
    readonly property alias colonItem: colon
    readonly property alias minutesItem: minutes
    readonly property alias ampmItem: ampm
    readonly property alias pillItem: pill
    readonly property alias pillTextItem: pillText

    // Caelestia point sizes: headline.medium 28, body.medium 14.
    function px(pt) { return pt * 96 / 72; }

    spacing: 12 * s

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: 4 * root.s

        Text {
            id: hours
            text: root.hourText
            font.family: root.clockFont
            font.pixelSize: root.px(28 * 2.2 * root.s)
            font.weight: Font.Bold
            color: root.primary
        }

        Text {
            id: colon
            text: ":"
            font.family: root.clockFont
            font.pixelSize: root.px(28 * 2.2 * root.s)
            color: root.tertiary
            opacity: 0.8
            Layout.topMargin: -12 * root.s
        }

        Text {
            id: minutes
            text: root.minuteText
            font.family: root.clockFont
            font.pixelSize: root.px(28 * 2.2 * root.s)
            font.weight: Font.Bold
            color: root.secondary
        }

        Text {
            id: ampm
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: 12 * root.s
            text: root.amPmText
            font.family: root.sansFont
            font.pixelSize: root.px(14 * root.s)
            font.weight: Font.Medium
            color: root.secondary
            opacity: 0.85
        }
    }

    Rectangle {
        id: pill
        Layout.alignment: Qt.AlignHCenter
        Layout.preferredHeight: pillText.implicitHeight + (root.stackedPill ? 4 * root.s * 1.6 : 8 * root.s * 1.4)
        Layout.preferredWidth: pillText.implicitWidth + (root.stackedPill ? 12 * root.s * 1.8 : 16 * root.s * 1.8)
        radius: height / 2
        color: Qt.alpha(root.stackedPill ? root.primary : root.secondary, root.stackedPill ? 0.14 : 0.12)
        border.width: 1
        border.color: Qt.alpha(root.stackedPill ? root.primary : root.secondary, root.stackedPill ? 0.25 : 0.22)

        Text {
            id: pillText
            anchors.centerIn: parent
            text: root.stackedPill ? "MON, NOV 23" : root.dateText
            font.family: root.sansFont
            font.pixelSize: root.px(14 * root.s)
            font.letterSpacing: root.stackedPill ? 2 : 1
            font.weight: root.stackedPill ? Font.Bold : Font.Medium
            color: root.stackedPill ? root.primary : root.secondary
        }
    }
}
