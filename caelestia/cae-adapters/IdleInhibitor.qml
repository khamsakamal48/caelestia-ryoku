pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import shell.services as R

// Adapter: Caelestia's keep-awake over Ryoku's. Ryoku's shell already owns
// Keep Awake (Flags.keepAwake in ~/.local/state/ryoku/flags.json, which drives
// ryoku-cmd-caffeine's systemd-inhibit plus a Wayland idle inhibitor), so this
// holds no inhibitor or state of its own: the utilities card, Ryoku's Controls
// and every other Ryoku surface flip and show the same flag.
Singleton {
    id: root

    property bool enabled: R.Flags.keepAwake
    readonly property date enabledSince: R.Flags.keepAwakeSince > 0 ? new Date(R.Flags.keepAwakeSince) : new Date()

    // A toggle writes `enabled`, which breaks the binding above; push it to
    // Ryoku and follow Ryoku's flag again from here on.
    onEnabledChanged: {
        if (R.Flags.keepAwake !== enabled)
            R.Flags.keepAwake = enabled;
        enabled = Qt.binding(() => R.Flags.keepAwake);
    }

    IpcHandler {
        function isEnabled(): bool {
            return R.Flags.keepAwake;
        }

        function toggle(): void {
            R.Flags.keepAwake = !R.Flags.keepAwake;
        }

        function enable(): void {
            R.Flags.keepAwake = true;
        }

        function disable(): void {
            R.Flags.keepAwake = false;
        }

        target: "idleInhibitor"
    }
}
