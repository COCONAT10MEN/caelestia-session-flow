// SPDX-License-Identifier: MIT
// A piece of the password card that rises into place after the card opens.
import QtQuick

Item {
    id: bit

    property bool go: false
    property int order: 0
    property real popScale: 0.85
    property real p: 0

    width: childrenRect.width
    height: childrenRect.height
    opacity: Math.min(1, p * 1.6)
    scale: popScale + (1 - popScale) * p
    transform: Translate { y: (1 - bit.p) * 22 }

    onGoChanged: if (go) anim.restart()

    SequentialAnimation {
        id: anim
        PauseAnimation { duration: 60 + bit.order * 55 }
        NumberAnimation {
            target: bit
            property: "p"
            from: 0
            to: 1
            duration: 560
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1]
        }
    }
}
