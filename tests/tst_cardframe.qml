// Measures the frames right after the password card opens (qmltestrunner).
// Run: tests/measure-card.sh   (prints the slowest frame and the frame gaps)
import QtQuick
import QtTest
import "session-flow"
Item {
    id: top
    width: 1920; height: 1080
    SessionFlowLock { id: lock; anchors.fill: parent; testMode: true; userName: "tester"; avatar: "file://" + Qt.resolvedUrl("face").toString().replace("file://", "") }
    property var gaps: []
    // One tick per frame; frameTime = time since the previous frame (s).
    FrameAnimation {
        id: ticker
        running: false
        onTriggered: top.gaps.push(Math.round(frameTime * 1000))
    }
    TestCase {
        name: "CardFrame"; when: windowShown
        function test_open() {
            tryCompare(lock, "ready", true, 15000);
            tryVerify(() => lock.phase === "idle", 8000);
            wait(2000);
            top.gaps = [];
            ticker.running = true;
            wait(300);                       // baseline: card closed
            console.warn("CARDFRAME open");
            const base = top.gaps.length;
            keyClick(Qt.Key_A);
            wait(1200);
            ticker.running = false;
            const before = top.gaps.slice(2, base);
            const after = top.gaps.slice(base);
            console.warn("CARDFRAME before max " + Math.max(...before) + " ms (normal frame " + before[Math.floor(before.length / 2)] + " ms)");
            console.warn("CARDFRAME open   max " + Math.max(...after) + " ms at frame " + after.indexOf(Math.max(...after)));
            // Then the first typed character (the first password dot), and a second one.
            for (const key of [Qt.Key_X, Qt.Key_Y]) {
                top.gaps = [];
                ticker.running = true;
                keyClick(key);
                wait(900);
                ticker.running = false;
                const g = top.gaps.slice(0);
                console.warn("CARDFRAME type " + key + " max " + Math.max(...g) + " ms at frame " + g.indexOf(Math.max(...g)) + "; first " + JSON.stringify(g.slice(0, 12)));
            }
        }
    }
}
