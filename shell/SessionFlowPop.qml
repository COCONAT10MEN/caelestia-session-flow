// caelestia-session-flow:managed
// Installed into the shell by the Session Flow plugin
// (https://github.com/COCONAT10MEN/caelestia-session-flow) and removed by its revert.
//
// One per desktop icon and widget: puts it away while the screen is locked and plays its
// own "appear" animation again after unlocking, in a wave from the middle of the screen.

import QtQuick
import qs.services

Timer {
    id: pop

    required property Item item
    readonly property bool shown: SessionFlowIntro.desktopShown

    function waveDelay(): int {
        const w = item.Window.width, h = item.Window.height;
        if (!(w > 0 && h > 0))
            return 0;
        const c = item.mapToItem(null, item.width / 2, item.height / 2);
        const dx = c.x / w - 0.5, dy = c.y / h - 0.5;
        return Math.round(Math.min(1, Math.sqrt(dx * dx + dy * dy) / 0.7072) * SessionFlowIntro.waveSpread);
    }

    onShownChanged: {
        stop();
        if (!shown) {
            item.appear = 0;
            return;
        }
        interval = Math.max(1, waveDelay());
        start();
    }
    onTriggered: item.appear = 1

    // Made while the screen is locked (the shell starting at boot): start put away.
    Component.onCompleted: {
        if (!shown)
            Qt.callLater(() => {
                if (!pop.shown && !pop.running)
                    pop.item.appear = 0;
            });
    }
}
