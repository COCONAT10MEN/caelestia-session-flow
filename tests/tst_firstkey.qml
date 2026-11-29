// First typed password character: how long the key takes to handle, and the frame after it,
// compared with the second and third characters. Run: tests/run.sh boot tst_firstkey.qml
import QtQuick
import QtTest
import "session-flow"
Item {
    width: 1280; height: 720
    SessionFlowLock { id: lock; anchors.fill: parent; testMode: true; userName: "tester" }
    property double lastSwap: 0
    property double maxGap: 0
    Connections {
        target: lock.Window.window
        function onFrameSwapped() { const n = Date.now(); if (lastSwap > 0) maxGap = Math.max(maxGap, n - lastSwap); lastSwap = n; }
    }
    TestCase {
        name: "FirstKey"; when: windowShown
        function typeOne(key, label) {
            wait(400);
            maxGap = 0; lastSwap = 0;
            const t0 = Date.now();
            keyClick(key);
            const t1 = Date.now();
            wait(120);
            console.warn(`[firstkey] ${label}: handled in ${t1 - t0} ms, slowest frame after ${maxGap} ms`);
        }
        function test_firstkey() {
            tryCompare(lock, "ready", true, 15000);
            tryVerify(() => lock.phase === "idle", 14000);
            wait(1200);
            lock.activePasswordPill.forceActiveFocus();
            keyClick(Qt.Key_A);
            compare(lock.phase, "card");
            wait(900);
            typeOne(Qt.Key_X, "char 1");
            typeOne(Qt.Key_Y, "char 2");
            typeOne(Qt.Key_Z, "char 3");
        }
    }
}
