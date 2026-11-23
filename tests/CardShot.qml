// Opens the lock screen's password card in a window (test mode) for a look.
import QtQuick
import QtQuick.Window
import "session-flow"
Window {
    width: 1920; height: 1080; visible: true; title: "csf card"; color: "black"
    SessionFlowLock { id: lock; anchors.fill: parent; testMode: true; userName: "tester" }
    Timer { running: lock.phase === "idle"; interval: 1200; onTriggered: lock.toCard() }
}
