import QtQuick
import Quickshell
import "../../../services"

// Ryoku's control menu (Super+Escape, route `sidebar-left`) as this item's
// sidebar contribution. It draws nothing: a request is handed to the Controls
// drawer in Caelestia's frame (qml/kamal/controls/ControlsDrawer.qml) on the
// same output, toggling it, and Ryoku's host is closed at once. Ryoku's host
// keeps a full-screen overlay with exclusive keyboard focus while it is open,
// which would take focus from the frame and close the drawer straight away,
// so the drawer opens only after the host has gone.
Item {
    id: root

    property var screen
    property real us: 1
    property bool active: false
    property real availableWidth: 0
    property real availableHeight: 0
    readonly property string placement: "right"

    readonly property var screenState: {
        const s = Quickshell.screens.find(q => q === root.screen || q.name === root.screen?.name);
        return s ? ShellState.forScreen(s) : null;
    }

    signal closeRequested()

    function handOff(): void {
        if (!root.active)
            return;
        handOffTimer.opening = !(root.screenState?.controls ?? false);
        root.closeRequested();
        handOffTimer.restart();
    }

    width: 0
    height: 0
    onActiveChanged: root.handOff()
    Component.onCompleted: Qt.callLater(root.handOff)

    // Long enough for the compositor to unmap Ryoku's overlay.
    Timer {
        id: handOffTimer

        property bool opening

        interval: 80
        onTriggered: {
            if (root.screenState)
                root.screenState.controls = handOffTimer.opening;
        }
    }
}
