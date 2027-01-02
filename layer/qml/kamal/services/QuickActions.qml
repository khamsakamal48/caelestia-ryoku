pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Scheme
import shell.services as R
import "../../services"
import "../../utils"

// State and actions behind the utilities panel's extra quick toggles, all routed
// through Ryoku (its theme writer, daemon, touchpad action and services) so the
// panel and Ryoku's own Controls never disagree.
Singleton {
    id: root

    // ── light / dark ────────────────────────────────────────────────────────
    // `dark` reads the live palette, so it is right whatever the stored mode.
    // Ryoku's Hub writer owns matugen.json and stores one mode: "light", "dark",
    // or an automatic one ("sun", "smart") that ryoku-shell resolves live.
    // Writing a fixed mode over an automatic one would switch it off for good,
    // so with an automatic mode stored the toggle is a temporary override: it
    // remembers the automatic mode and puts it back at the next sunrise or
    // sunset (12 h when the weather has no sun times).
    readonly property bool dark: !Colours.light
    property string storedMode: ""
    readonly property bool autoMode: storedMode === "sun" || storedMode === "smart"

    // Takes the new mode as stored at once and writes it one write at a time.
    // Until the last write is done the file may still hold an older mode, so it
    // is not read (nor the override judged against it) while `writing`.
    property bool writing
    property string writtenMode

    function setMode(mode: string): void {
        root.storedMode = mode;
        if (!root.writing)
            root.startWrite();
    }

    function startWrite(): void {
        root.writing = true;
        root.writtenMode = root.storedMode;
        writer.running = true;
    }

    function writeDone(): void {
        if (root.storedMode !== root.writtenMode) {
            root.startWrite();
            return;
        }
        root.writing = false;
        modeFile.reload();
    }

    Process {
        id: writer

        command: ["ryoku-hub", "desktop", "matugen", "set", JSON.stringify({
                mode: root.writtenMode
            })]
        onRunningChanged: {
            if (!running)
                Qt.callLater(root.writeDone);
        }
    }

    // Every light/dark switch of this shell comes through here: the quick
    // toggle, Nexus's Dark theme row and the launcher's light and dark actions.
    function requestMode(mode: string): void {
        const o = root.override;
        if (root.autoMode && (mode === "light" || mode === "dark")) {
            if (mode === (root.dark ? "dark" : "light"))
                return;
            const restore = root.storedMode;
            root.setMode(mode);
            root.saveOverride({
                restore,
                wrote: mode,
                until: root.nextSunEdge(Date.now())
            });
        } else if (o && root.storedMode === o.wrote && (mode === "light" || mode === "dark")) {
            // Switching back ends the override: the automatic mode takes over again.
            if (mode === o.wrote)
                return;
            root.clearOverride();
            root.setMode(o.restore);
        } else {
            root.clearOverride();
            root.setMode(mode);
        }
    }

    function toggleDark(): void {
        root.requestMode(root.dark ? "light" : "dark");
    }

    // "06:58", "6:58 AM" -> seconds after midnight, or -1
    function clockToSec(clock: string): int {
        const m = /^\s*(\d{1,2}):(\d{2})\s*(AM|PM)?\s*$/i.exec(String(clock || ""));
        if (!m || Number(m[2]) > 59)
            return -1;
        let h = Number(m[1]);
        if (m[3]) {
            if (h < 1 || h > 12)
                return -1;
            h = (h % 12) + (m[3].toUpperCase() === "PM" ? 12 : 0);
        } else if (h > 23) {
            return -1;
        }
        return h * 3600 + Number(m[2]) * 60;
    }

    // The next sunrise or sunset after `now` (epoch ms), from Ryoku's weather.
    function nextSunEdge(now: real): real {
        const cur = R.Weather.current;
        const edges = [root.clockToSec(cur?.sunrise ?? ""), root.clockToSec(cur?.sunset ?? "")].filter(s => s >= 0);
        if (edges.length === 0)
            return now + 12 * 3600 * 1000;
        const midnight = new Date(now);
        midnight.setHours(0, 0, 0, 0);
        let best = Infinity;
        for (const s of edges)
            for (const day of [0, 1]) {
                const t = midnight.getTime() + (day * 86400 + s) * 1000;
                if (t > now && t < best)
                    best = t;
            }
        return best;
    }

    property var override: null

    function saveOverride(o: var): void {
        root.override = o;
        overrideFile.setText(JSON.stringify(o));
    }

    function clearOverride(): void {
        if (root.override === null)
            return;
        root.override = null;
        Quickshell.execDetached(["rm", "-f", overrideFile.path]);
    }

    // Put the automatic mode back once the override has run its course. If the
    // stored mode is no longer the one the toggle wrote, someone chose another
    // mode since (Ryoku Settings), so the override is simply dropped.
    function checkOverride(): void {
        const o = root.override;
        if (!o || !modeFile.loaded || root.writing)
            return;
        if (root.storedMode !== o.wrote) {
            root.clearOverride();
            return;
        }
        if (Date.now() >= (o.until ?? 0)) {
            root.clearOverride();
            root.setMode(o.restore);
        }
    }

    FileView {
        id: modeFile

        property bool loaded

        path: `${Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"}/ryoku/matugen.json`
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (root.writing)
                return;
            try {
                root.storedMode = JSON.parse(text()).mode ?? "";
            } catch (e) {}
            loaded = true;
            root.checkOverride();
        }
    }

    FileView {
        id: overrideFile

        path: `${Paths.state}/theme-override.json`
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const o = JSON.parse(text());
                if (o && o.restore && o.wrote)
                    root.override = o;
            } catch (e) {}
            root.checkOverride();
        }
    }

    Timer {
        interval: 60000
        running: root.override !== null
        repeat: true
        onTriggered: root.checkOverride()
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
