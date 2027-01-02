pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import shell.services as R

// What the two Keep awake switches (the utilities card and Ryoku's Controls)
// leave out. Both follow R.Flags.keepAwake, which misses two things:
//
// - Ryoku's sleep block can be held without the flag (`ryoku-cmd-caffeine start`
//   in a terminal). refresh() then turns the flag on, so both switches show it
//   and either one can turn it off.
// - The idle policy may have no sleep step at all (fixes/README.md, fix 16), so
//   the machine stays awake with Keep awake off. `neverSleeps` says so.
//
// refresh() runs when either panel opens.
Singleton {
    id: root

    // `ryoku-power idle get`; null until read.
    property var policy: null
    readonly property var stage: policy ? (UPower.onBattery ? policy.battery : policy.ac) ?? null : null
    readonly property bool neverSleeps: stage !== null && (policy.enabled === false || !(stage.suspendSec > 0))

    // The block outlives the flag for a moment while Ryoku turns it off, so it
    // counts only when a second look, after `recheck`, still finds it.
    property bool seenOnce

    function refresh(): void {
        seenOnce = false;
        recheck.stop();
        readPolicy.running = true;
        readBlocks.running = true;
    }

    Connections {
        target: R.Flags

        function onKeepAwakeChanged(): void {
            root.seenOnce = false;
            recheck.stop();
        }
    }

    Timer {
        id: recheck

        interval: 2000
        onTriggered: readBlocks.running = true
    }

    Process {
        id: readPolicy

        command: ["ryoku-power", "idle", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.policy = JSON.parse(text);
                } catch (e) {
                    root.policy = null;
                }
            }
        }
    }

    Process {
        id: readBlocks

        command: ["systemd-inhibit", "--list", "--no-legend", "--no-pager"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (R.Flags.keepAwake || !text.includes("Ryoku caffeine mode"))
                    return;
                if (root.seenOnce) {
                    R.Flags.keepAwake = true;
                } else {
                    root.seenOnce = true;
                    recheck.restart();
                }
            }
        }
    }
}
