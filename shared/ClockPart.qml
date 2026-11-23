// SPDX-License-Identifier: MIT
// One part of the clock (hours, minutes, AM/PM), placed by its centre so it can
// travel and scale smoothly between the big lock clock and the card.
import QtQuick

Item {
    id: part

    property alias text: flow.text
    property alias colour: flow.colour
    property alias shown: flow.shown
    property alias stagger: flow.stagger
    property int size: 150
    property int weight: Font.Bold
    property string fontFamily
    property real cx: 0
    property real cy: 0
    property real s: 1

    x: cx - flow.width / 2
    y: cy - flow.height / 2
    width: flow.width
    height: flow.height
    scale: s

    FlowText {
        id: flow
        stagger: 55
        rise: part.size * 0.25
        font.family: part.fontFamily
        font.pixelSize: part.size
        font.weight: part.weight
    }
}
