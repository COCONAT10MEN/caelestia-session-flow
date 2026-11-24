// Lock screen walk-through with real key events (qmltestrunner). Run tests/run.sh.
import QtQuick
import QtTest
import "session-flow"
Item {
    width: 1280; height: 720
    SessionFlowLock { id: lock; anchors.fill: parent; testMode: true; userName: "tester" }
    TestCase {
        name: "Flow"; when: windowShown
        function test_flow() {
            tryCompare(lock, "ready", true, 15000);
            tryVerify(() => lock.phase === "idle", 14000, "should reach the clock (boot=" + lock.bootMode + ")");
            if (lock.bootMode) verify(lock.logoGone === 1, "logo should have wound back");
            wait(1200);
            lock.activePasswordPill.forceActiveFocus();
            keyClick(Qt.Key_A);
            compare(lock.phase, "card", "any key opens the card");
            wait(900);
            compare(lock.activePasswordPill.text, "", "that key is not typed");
            keyClick(Qt.Key_X); keyClick(Qt.Key_Return);
            compare(lock.message, "Incorrect password");
            keyClick(Qt.Key_T); keyClick(Qt.Key_E); keyClick(Qt.Key_S); keyClick(Qt.Key_T);
            let unlocked = false; lock.testUnlocked.connect(() => unlocked = true);
            keyClick(Qt.Key_Return);
            tryVerify(() => unlocked, 3000, "right password unlocks");
        }
    }
}
