// Caelestia's horizontal desktop clock ("wide" mode), ported from Caelestia KDE's
// shell/modules/background/DesktopClock.qml (GPL-3.0, (c) ladybug-me and the
// Caelestia contributors). Same layout, fonts, sizes and colours, with the
// Tokens/Colours singletons replaced by plain values so it runs on the lock screen.
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root

    property real s: 1                       // wideScale
    property string clockFont: "Rubik"
    property string sansFont: ""
    property color primary: "#ffb4a9"
    property color secondary: "#e7bdb6"
    property color tertiary: "#dec38c"
    property string hourText: "07"
    property string minuteText: "35"
    property string amPmText: "AM"
    property string monthText: "NOVEMBER"
    property string dayText: "23"
    property string weekdayText: "Monday"

    readonly property alias hoursItem: hours
    readonly property alias colonItem: colon
    readonly property alias minutesItem: minutes
    readonly property alias ampmItem: ampm
    readonly property alias dividerItem: divider
    readonly property alias monthItem: month
    readonly property alias dayItem: day
    readonly property alias weekdayItem: weekday

    // Caelestia point sizes: headline.medium 28, title.medium 16, body.large 16.
    function px(pt) { return pt * 96 / 72; }

    spacing: 16 * s

    RowLayout {
        spacing: 8 * root.s

        Text {
            id: hours
            text: root.hourText
            font.family: root.clockFont
            font.pixelSize: root.px(28 * 2.8 * root.s)
            font.weight: Font.Bold
            color: root.primary
        }

        Text {
            id: colon
            text: ":"
            font.family: root.clockFont
            font.pixelSize: root.px(28 * 2.8 * root.s)
            color: root.tertiary
            opacity: 0.8
            Layout.topMargin: -16 * 1.5 * root.s
        }

        Text {
            id: minutes
            text: root.minuteText
            font.family: root.clockFont
            font.pixelSize: root.px(28 * 2.8 * root.s)
            font.weight: Font.Bold
            color: root.secondary
        }

        Text {
            id: ampm
            Layout.alignment: Qt.AlignTop
            Layout.topMargin: 16 * 1.4 * root.s
            text: root.amPmText
            font.family: root.sansFont
            font.pixelSize: root.px(16 * root.s)
            color: root.secondary
        }
    }

    Rectangle {
        id: divider
        Layout.fillHeight: true
        Layout.preferredWidth: 4 * root.s
        Layout.topMargin: 12 * root.s
        Layout.bottomMargin: 12 * root.s
        radius: width / 2
        color: root.primary
        opacity: 0.7
    }

    ColumnLayout {
        spacing: 0

        Text {
            id: month
            text: root.monthText
            font.family: root.sansFont
            font.pixelSize: root.px(16 * root.s)
            font.letterSpacing: 4
            font.weight: Font.Bold
            color: root.secondary
        }

        Text {
            id: day
            text: root.dayText
            font.family: root.sansFont
            font.pixelSize: root.px(28 * root.s)
            font.letterSpacing: 2
            font.weight: Font.Medium
            color: root.primary
        }

        Text {
            id: weekday
            text: root.weekdayText
            font.family: root.sansFont
            font.pixelSize: root.px(16 * root.s)
            font.letterSpacing: 2
            color: root.secondary
            opacity: 0.9
        }
    }
}
