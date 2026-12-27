pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import Caelestia.I18n

// Wireless displays (Miracast) for the utilities panel's card and Super+Shift+K.
// ~/.local/bin/kamal-cast (cast/ in the repo) searches and casts; the cast runs
// as a user service and keeps its state in one file, watched here, so it
// outlives a shell reload. Searching uses the Wi-Fi radio, so it is only ever
// done on request.
Singleton {
    id: root

    readonly property string helper: `${Quickshell.env("HOME")}/.local/bin/kamal-cast`
    // Without the helper (install.sh leaves it out on a Mac) the card is hidden.
    property bool available: false

    // idle | connecting | casting | failed
    property string phase: "idle"
    property string displayName: ""
    property string mode: ""
    property string message: ""
    // The TV link and the Wi-Fi are on different channels of the one radio.
    property bool slowNet: false

    property var displays: []
    property bool searched: false
    property string searchError: ""
    property bool extend: false

    readonly property bool searching: scanner.running
    readonly property bool active: phase === "connecting" || phase === "casting"
    readonly property bool stopping: stopper.running

    function scan(): void {
        if (!available || searching || active || stopping)
            return;
        searchError = "";
        if (phase === "failed")
            phase = "idle";
        scanner.running = true;
    }

    function connect(display: var): void {
        if (searching || active || stopping || starter.running)
            return;
        displayName = display.name;
        mode = extend ? "extend" : "mirror";
        message = "";
        slowNet = false;
        phase = "connecting";
        starter.command = [helper, "start", display.address, display.name, mode];
        starter.running = true;
    }

    function stop(): void {
        if (!stopping)
            stopper.running = true;
    }

    function apply(text: string): void {
        let s;
        try {
            s = JSON.parse(text);
        } catch (e) {
            return;
        }
        const was = root.phase;
        root.displayName = s.name ?? "";
        root.mode = s.mode ?? "";
        root.message = s.message ?? "";
        root.slowNet = s.slowNet ?? false;
        root.phase = s.state ?? "idle";
        // The panel is usually closed by the time a cast breaks off.
        if (was === "casting" && root.phase === "failed")
            Toaster.toast(Tr.tr("Wireless display"), root.message, "cast", Toast.Warning);
    }

    Process {
        id: scanner

        command: [root.helper, "scan"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.displays = r.displays;
                    root.searchError = r.error;
                } catch (e) {
                    root.displays = [];
                    root.searchError = Tr.tr("The cast helper is missing. Re-run install.sh");
                }
                root.searched = true;
            }
        }
    }

    Process {
        id: starter

        onExited: stateFile.reload()
    }

    Process {
        id: stopper

        command: [root.helper, "stop"]
        onExited: stateFile.reload()
    }

    // Writes the state file if there is none yet, and clears a stale one.
    Process {
        running: true
        command: [root.helper, "status"]
        // A helper that is not there never starts, so it never exits either.
        onExited: {
            root.available = true;
            stateFile.path = `${Quickshell.env("XDG_RUNTIME_DIR")}/kamal-cast/state.json`;
        }
    }

    FileView {
        id: stateFile

        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.apply(text())
    }
}
