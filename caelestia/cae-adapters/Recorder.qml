pragma Singleton

import QtQuick
import Quickshell
import shell.services as R

// Adapter: Caelestia's Recorder interface over Ryoku's recorder (ryoku-cmd-record
// via R.Recorder), so the utilities panel starts, pauses and stops Ryoku's own
// recordings and shows one in progress however it was started.
// Caelestia's start flags: "-r" region, "-s" with sound ("-sr" both).
Singleton {
    id: root

    readonly property bool running: R.Recorder.active
    readonly property bool paused: R.Recorder.paused
    readonly property real elapsed: R.Recorder.elapsedSec
    // Ref counts users of Caelestia's service so it can idle; Ryoku's always runs.
    property int refCount: 0

    function start(extraArgs = []): void {
        const flags = extraArgs.join("");
        const args = [flags.includes("r") ? "--region" : "--fullscreen"];
        if (flags.includes("s"))
            args.push("--with-desktop-audio");
        R.Recorder.start(args);
    }

    function stop(): void {
        R.Recorder.stop();
    }

    function togglePause(): void {
        R.Recorder.togglePause();
    }
}
