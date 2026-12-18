pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import shell.services as R
import "../../services"

// State and actions behind the utilities panel's extra quick toggles, all routed
// through Ryoku (its theme writer, daemon, touchpad action and services) so the
// panel and Ryoku's own Controls never disagree.
Singleton {
    id: root

    // ── light / dark ────────────────────────────────────────────────────────
    // Reads the live palette, so it is right for "sun"/"smart" modes too. Ryoku's
    // Hub writer owns matugen.json; the shell daemon repaints from it.
    readonly property bool dark: !Colours.light
    function toggleDark(): void {
        Quickshell.execDetached(["ryoku-hub", "desktop", "matugen", "set", JSON.stringify({
                mode: root.dark ? "light" : "dark"
            })]);
    }

    // ── airplane mode: Wi-Fi and Bluetooth radios together ──────────────────
    readonly property bool airplane: !R.Toggles.wifiOn && !R.Toggles.btOn
    function toggleAirplane(): void {
        const off = !root.airplane;
        if (R.Toggles.wifiOn === off)
            R.Toggles.toggleWifi();
        if (R.Toggles.btOn === off)
            R.Toggles.toggleBt();
    }
}
