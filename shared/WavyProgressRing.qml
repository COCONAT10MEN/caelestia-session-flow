// SPDX-License-Identifier: MIT
// Copyright (c) 2026 COCONAT10MEN (https://github.com/COCONAT10MEN)
//
// Material 3 Expressive circular wavy progress indicator (determinate). A clean ring
// that turns wavy while it runs and settles back into a clean full circle at the end,
// like Material's: flat for the first 10% and the last 5% of the lap, wavy in between,
// the wave travelling along it. The rest of the ring is a muted track with a gap on
// each side of the indicator.
import QtQuick
import QtQuick.Shapes

Item {
    id: ring

    property real progress: 0            // 0..1
    property color colour: "#ffb4a9"
    property color trackColour: "#5d3f3b"
    property real stroke: 5
    property real amplitude: 2.2         // px at full waviness
    property real wavelength: 15         // px along the ring
    property real gap: 4                 // px between the indicator and the track
    property real waveSpeed: 1           // wavelengths per second

    property real wave: progress > 0.1 && progress < 0.95 ? 1 : 0
    Behavior on wave {
        NumberAnimation { duration: 450; easing.type: Easing.InOutQuad }
    }
    property real phase: 0
    NumberAnimation on phase {
        from: 0
        to: 2 * Math.PI
        duration: 1000 / ring.waveSpeed
        loops: Animation.Infinite
        running: ring.visible && ring.wave > 0
    }

    implicitWidth: 60
    implicitHeight: 60

    readonly property real r: Math.min(width, height) / 2 - stroke / 2 - amplitude
    readonly property real sweep: Math.max(0, Math.min(1, progress)) * 2 * Math.PI
    // The gap, as an angle, includes the round caps on both ends.
    readonly property real gapAngle: (gap + stroke) / Math.max(1, r)
    readonly property real trackSweep: 2 * Math.PI - sweep - 2 * gapAngle

    function indicatorPoints() {
        const cx = width / 2, cy = height / 2, a = wave * amplitude;
        const n = Math.max(2, Math.ceil(sweep * r / 1.2));
        const pts = [];
        for (let i = 0; i <= n; ++i) {
            const t = sweep * i / n;
            const rr = r + a * Math.sin(2 * Math.PI * (r * t) / wavelength - phase);
            pts.push(Qt.point(cx + rr * Math.cos(t - Math.PI / 2), cy + rr * Math.sin(t - Math.PI / 2)));
        }
        return pts;
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // Track: the part of the lap still to go.
        ShapePath {
            strokeColor: ring.trackSweep > 0.02 ? ring.trackColour : "transparent"
            strokeWidth: ring.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: ring.r
                radiusY: ring.r
                startAngle: (ring.sweep + ring.gapAngle) * 180 / Math.PI - 90
                sweepAngle: Math.max(0, ring.trackSweep) * 180 / Math.PI
            }
        }

        // Indicator.
        ShapePath {
            strokeColor: ring.sweep > 0.001 ? ring.colour : "transparent"
            strokeWidth: ring.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathPolyline { path: ring.indicatorPoints() }
        }
    }
}
