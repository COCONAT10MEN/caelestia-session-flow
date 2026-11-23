// caelestia-session-flow: replaces Caelestia's LockScreen.qml while the plugin is on.
// The original is kept next to it as LockScreen.qml.csf-orig and comes back when the
// plugin is turned off (or after caelestia-update, until the shell starts again).
//
// Loads the Session Flow lock screen; if that ever fails to load, Caelestia's own
// LockScreenUi is used instead. Either way kscreenlocker does the authentication and
// the session stays locked until it says so.
import QtQuick

Item {
    id: root

    property bool locked: true
    property bool viewVisible: false
    property string notification

    signal clearPassword()
    signal notificationRepeated()

    readonly property var lockScreenUi: flow.status === Loader.Ready ? flow.item : stock.item

    onViewVisibleChanged: {
        if (!viewVisible) {
            root.clearPassword();
            return;
        }
        if (lockScreenUi && typeof lockScreenUi.ensureAuthenticating === "function") {
            lockScreenUi.ensureAuthenticating();
            if (lockScreenUi.activePasswordPill)
                lockScreenUi.activePasswordPill.forceActiveFocus();
        }
    }

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true
    implicitWidth: 800
    implicitHeight: 600

    Loader {
        id: flow
        anchors.fill: parent
        focus: true
        source: Qt.resolvedUrl("session-flow/SessionFlowLock.qml")
        // The locker can leave focus here instead of on the lock screen inside.
        Keys.onPressed: event => {
            if (item && typeof item.handleKey === "function")
                item.handleKey(event);
        }
    }

    focus: true
    Keys.onPressed: event => {
        if (flow.item && typeof flow.item.handleKey === "function")
            flow.item.handleKey(event);
    }

    Loader {
        id: stock
        anchors.fill: parent
        active: flow.status === Loader.Error || flow.status === Loader.Null
        source: Qt.resolvedUrl("LockScreenUi.qml")
    }
}
