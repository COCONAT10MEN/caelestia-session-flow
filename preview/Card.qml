// SPDX-License-Identifier: MIT
// A lock screen card that pops in with Caelestia's expressive spatial curve.
import QtQuick

Rectangle {
    id: card

    property real p: 0
    property color tint: "#271d1c"

    color: Qt.rgba(tint.r, tint.g, tint.b, 0.62)
    radius: 26
    opacity: Math.max(0, Math.min(1, p * 1.4))
    scale: 0.9 + 0.1 * p
    transform: Translate { y: (1 - card.p) * 28 }

    function pop(): void { anim.restart(); }

    NumberAnimation {
        id: anim
        target: card
        property: "p"
        from: 0
        to: 1
        duration: 650
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1]
    }
}
