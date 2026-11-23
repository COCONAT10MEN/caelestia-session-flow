// SPDX-License-Identifier: MIT
// Text that writes itself in letter by letter with the same pop and overshoot as
// Caelestia's logo, and lifts itself out the same way.
import QtQuick

Row {
    id: root

    property string text
    property bool shown: false
    // Start fully written (no write-in animation), e.g. to pick up from the boot splash.
    property bool startShown: false
    property int stagger: 45
    property int inDuration: 650
    property int outDuration: 320
    property real rise: 26
    property color colour: "white"
    property color accent: colour
    property int accentCount: 0
    property font font

    spacing: 0

    Repeater {
        model: root.text.length

        Item {
            id: letter

            required property int index
            property real p: root.startShown ? 1 : 0

            width: glyph.implicitWidth
            height: glyph.implicitHeight

            Text {
                id: glyph

                text: root.text[letter.index] === " " ? " " : root.text[letter.index]
                font: root.font
                color: letter.index < root.accentCount ? root.accent : root.colour
                opacity: Math.max(0, Math.min(1, letter.p))
                y: root.shown ? (1 - letter.p) * root.rise : -(1 - letter.p) * root.rise * 0.7
                scale: 0.55 + 0.45 * letter.p
                transformOrigin: Item.Bottom
            }

            SequentialAnimation {
                id: inAnim
                PauseAnimation { duration: letter.index * root.stagger }
                NumberAnimation {
                    target: letter
                    property: "p"
                    to: 1
                    duration: root.inDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: [0.38, 1.21, 0.22, 1.0, 1, 1]
                }
            }

            SequentialAnimation {
                id: outAnim
                PauseAnimation { duration: letter.index * root.stagger * 0.35 }
                NumberAnimation {
                    target: letter
                    property: "p"
                    to: 0
                    duration: root.outDuration
                    easing.type: Easing.InCubic
                }
            }

            Connections {
                target: root
                function onShownChanged() {
                    if (root.shown) {
                        outAnim.stop();
                        inAnim.restart();
                    } else {
                        inAnim.stop();
                        outAnim.restart();
                    }
                }
            }
        }
    }
}
