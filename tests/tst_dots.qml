// Types a few characters and saves a picture of the password field (tests/run-dots.sh).
import QtQuick
import QtTest
import "session-flow"
Item {
    width: 1920; height: 1080
    SessionFlowLock { id: lock; anchors.fill: parent; testMode: true; userName: "tester" }
    TestCase {
        name: "Dots"; when: windowShown
        function test_dots() {
            tryCompare(lock, "ready", true, 15000);
            tryVerify(() => lock.phase === "idle", 14000);
            wait(800);
            keyClick(Qt.Key_A);
            wait(1200);
            for (const k of [Qt.Key_X, Qt.Key_Y, Qt.Key_Z, Qt.Key_W]) { keyClick(k); wait(120); }
            wait(1200);
            const img = grabImage(lock);
            img.save(Qt.resolvedUrl("dots.png").toString().replace("file://", ""));
        }
    }
}
