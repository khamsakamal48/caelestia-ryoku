pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import shell.services as R
import "../../services"
import "../../utils"

// Break reminders, after GNOME's Wellbeing: short eye breaks (look away) and
// movement breaks (stand up, walk). Each kind has a clock of active time that
// only runs while someone is at the desk (not idle, not locked, displays on);
// being away for at least a break's length counts as that break.
//
// A movement break that nothing announced opens with a grace window in which
// Skip and Snooze just close it: you are plainly still at the desk. One you
// started yourself, or that followed the heads-up card, skips the grace: you
// have already been warned. After the grace window it is committed: shortcuts are held in an empty Hyprland submap, and however it
// ends (timer, "I'm back", Skip) the session locks through Ryoku's own
// fail-closed lock, the one Super+L runs. The break screen stays up until the
// lock is confirmed, so the desktop is never left open while you are away. A
// marker in $XDG_RUNTIME_DIR survives a shell crash or reload mid-break and
// locks on the next start. A break whose timer runs out ends with a soft chime
// (breaks/chime.wav, made by layer/tools/gen-chime.py).
//
// Settings live in breaks.json beside Caelestia's shell.json (Paths.config,
// ~/.config/ryoku/caelestia); Caelestia's generated config model takes no new keys.
Singleton {
    id: root

    readonly property alias settings: settingsAdapter

    // "none" | "headsUp" | "break"
    property string phase: "none"
    // "eyes" | "movement"
    property string kind: "movement"
    property bool committed: false
    property bool locking: false
    property real breakStart: 0
    property real breakLen: 0
    property real headsUpEnd: 0
    property real now: Date.now()

    // Active seconds since the last break of each kind.
    property real eyesClock: 0
    property real moveClock: 0

    readonly property real eyesDue: Math.max(0.25, settingsAdapter.eyesEvery) * 60
    readonly property real moveDue: Math.max(0.5, settingsAdapter.moveEvery) * 60
    readonly property real eyesLen: Math.max(5, settingsAdapter.eyesFor)
    readonly property real moveLen: Math.max(0.25, settingsAdapter.moveFor) * 60

    readonly property bool active: phase === "break"
    readonly property real elapsed: active ? Math.max(0, (now - breakStart) / 1000) : 0
    readonly property real remaining: active ? Math.max(0, breakLen - elapsed) : 0
    readonly property real progress: active && breakLen > 0 ? Math.min(1, elapsed / breakLen) : 0
    readonly property real graceLeft: active && kind === "movement" && !committed ? Math.max(0, settingsAdapter.graceSec - elapsed) : 0
    readonly property real headsUpLeft: phase === "headsUp" ? Math.max(0, (headsUpEnd - now) / 1000) : 0
    readonly property real nextEyesIn: settingsAdapter.eyesEnabled ? Math.max(0, eyesDue - eyesClock) : -1
    readonly property real nextMoveIn: settingsAdapter.moveEnabled ? Math.max(0, moveDue - moveClock) : -1

    // Presence. Idle respects inhibitors, so a video that keeps the screen awake
    // also keeps the clocks running: watching is not a break. Ryoku's Keep Awake
    // counts as present too: it is a logind inhibitor, which ext-idle-notify
    // does not see, so sitting still with it on would read as a walk.
    readonly property int idleTimeout: 60
    property bool idleReady: false
    readonly property bool away: (idleReady && idle.isIdle && !R.Toggles.keepAwake) || R.Presence.dark
    property real awaySince: 0

    // Postponement: a call (a microphone capture stream or an open camera) or a focused fullscreen app.
    property bool inCall: false
    property real callCheckedAt: 0
    readonly property bool hasFullscreen: Hypr.focusedWorkspace?.toplevels.values.some(t => (t.lastIpcObject?.fullscreen ?? 0) > 1) ?? false
    readonly property string postponeReason: settingsAdapter.postponeInCalls && inCall ? "call" : settingsAdapter.postponeFullscreen && hasFullscreen ? "fullscreen" : ""

    readonly property string marker: `${Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"}/caelestia-break.committed`
    property bool started: false
    property int lockTries: 0

    function init(): void {
        if (started)
            return;
        started = true;
        crashCheck.running = true;
    }

    function fmt(sec: real): string {
        const s = Math.ceil(sec);
        if (s >= 3600)
            return `${Math.floor(s / 3600)}:${String(Math.floor(s % 3600 / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`;
        return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
    }

    // Rough "in 23 min" wording for tips and settings.
    function fmtIn(sec: real): string {
        if (sec < 0)
            return "";
        if (sec < 60)
            return `${Math.ceil(sec)} s`;
        return `${Math.round(sec / 60)} min`;
    }

    // --- actions -----------------------------------------------------------

    function startNow(k: string): void {
        if (phase === "break")
            return;
        begin(k === "eyes" ? "eyes" : "movement", true);
    }

    function snooze(): void {
        if (phase === "break" && committed)
            return;
        const k = phase === "headsUp" ? "movement" : kind;
        close(false);
        const back = Math.max(1, settingsAdapter.snoozeMin) * 60;
        if (k === "eyes")
            eyesClock = Math.max(0, eyesDue - back);
        else
            moveClock = Math.max(0, moveDue - back);
    }

    function skip(): void {
        if (phase === "break" && committed)
            lockThenClose();
        else
            close(true);
    }

    function imBack(): void {
        if (phase !== "break")
            return;
        if (committed)
            lockThenClose();
        else
            close(true);
    }

    function status(): string {
        return JSON.stringify({
            phase,
            kind,
            committed,
            locking,
            remaining: Math.ceil(remaining),
            nextEyesIn: Math.ceil(nextEyesIn),
            nextMoveIn: Math.ceil(nextMoveIn),
            postponed: postponeReason,
            away
        });
    }

    // --- state machine -----------------------------------------------------

    // warned: started by hand or after the heads-up, so a movement break commits at once.
    function begin(k: string, warned: bool): void {
        kind = k;
        committed = false;
        locking = false;
        lockTries = 0;
        breakStart = Date.now();
        now = breakStart;
        breakLen = k === "eyes" ? eyesLen : moveLen;
        phase = "break";
        if (warned && k === "movement")
            commit();
    }

    function chime(): void {
        if (!settingsAdapter.chime)
            return;
        chimeProc.running = false;
        chimeProc.running = true;
    }

    function commit(): void {
        committed = true;
        markerProc.command = ["touch", marker];
        markerProc.running = true;
        root.submap("caelestia-break");
    }

    // Hyprland only: the shortcut-holding submap is defined in ~/.config/hypr/user.lua.
    function submap(name: string): void {
        if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
            Quickshell.execDetached(["hyprctl", "dispatch", `hl.dsp.submap("${name}")`]);
    }

    function lockThenClose(): void {
        if (locking)
            return;
        locking = true;
        lockTries = 0;
        if (R.Presence.locked) {
            close(true);
            return;
        }
        R.SessionActions.run("lock");
        lockWatch.restart();
    }

    // Ends the break or heads-up. completed resets the clocks for that kind.
    function close(completed: bool): void {
        const wasCommitted = committed;
        const k = phase === "headsUp" ? "movement" : kind;
        phase = "none";
        committed = false;
        locking = false;
        lockWatch.stop();
        if (wasCommitted) {
            root.submap("reset");
            markerProc.command = ["rm", "-f", marker];
            markerProc.running = true;
        }
        if (completed) {
            eyesClock = 0;
            if (k === "movement")
                moveClock = 0;
        }
        saveClocks();
    }

    function naturalBreak(sec: real): void {
        if (sec >= eyesLen)
            eyesClock = 0;
        if (sec >= moveLen) {
            moveClock = 0;
            eyesClock = 0;
        }
    }

    function tick(): void {
        now = Date.now();

        if (phase === "break") {
            if (!committed && kind === "movement" && elapsed >= settingsAdapter.graceSec)
                commit();
            if (remaining <= 0 && !locking) {
                root.chime();
                if (committed)
                    lockThenClose();
                else
                    close(true);
            }
            return;
        }

        if (phase === "headsUp") {
            if (now >= headsUpEnd)
                begin("movement", true);
            return;
        }

        if (away)
            return;

        if (settingsAdapter.eyesEnabled)
            eyesClock += 1;
        if (settingsAdapter.moveEnabled)
            moveClock += 1;

        const moveIsDue = settingsAdapter.moveEnabled && moveClock >= moveDue;
        let eyesIsDue = settingsAdapter.eyesEnabled && eyesClock >= eyesDue;
        // A movement break due within 3 minutes rests the eyes too.
        if (eyesIsDue && !moveIsDue && settingsAdapter.moveEnabled && moveDue - moveClock < 180) {
            eyesClock = 0;
            eyesIsDue = false;
        }
        if (!moveIsDue && !eyesIsDue)
            return;

        // Know whether a call is on before interrupting (re-read at most every 20 s).
        if (settingsAdapter.postponeInCalls && now - callCheckedAt > 20000) {
            if (!callCheck.running)
                callCheck.running = true;
            return;
        }
        if (postponeReason)
            return;

        if (moveIsDue) {
            if (settingsAdapter.headsUp) {
                headsUpEnd = now + 60000;
                phase = "headsUp";
            } else {
                begin("movement", false);
            }
        } else {
            begin("eyes", false);
        }
    }

    function saveClocks(): void {
        if (!started)
            return;
        clockFile.setText(JSON.stringify({
            savedAt: Date.now(),
            eyesClock,
            moveClock
        }));
    }

    onAwayChanged: {
        if (away) {
            awaySince = Date.now() - (idleReady && idle.isIdle ? idleTimeout * 1000 : 0);
        } else if (awaySince > 0) {
            if (phase === "none") {
                naturalBreak((Date.now() - awaySince) / 1000);
                saveClocks();
            }
            awaySince = 0;
        }
    }

    Connections {
        target: R.Presence

        function onLockedChanged(): void {
            if (!R.Presence.locked)
                return;
            // Locked mid-break (by us, by Super+L, or by Ryoku's idle policy):
            // the screen is safe, so the break is done without a second lock.
            if (root.phase === "break")
                root.close(true);
            else if (root.phase === "headsUp")
                root.close(false);
        }
    }

    IdleMonitor {
        id: idle

        enabled: root.idleReady
        timeout: root.idleTimeout
        respectInhibitors: true
    }

    // IdleMonitor asks Wayland for its notification on creation: wait for the seat.
    Timer {
        running: root.started
        interval: 3000
        onTriggered: root.idleReady = true
    }

    Timer {
        running: root.started
        interval: 1000
        repeat: true
        onTriggered: root.tick()
    }

    Timer {
        running: root.started
        interval: 60000
        repeat: true
        onTriggered: root.saveClocks()
    }

    // Waits for the lock to cover the screen; re-asks twice, then trusts the lock client running.
    Timer {
        id: lockWatch

        interval: 4000
        repeat: true
        onTriggered: {
            if (!root.locking) {
                stop();
                return;
            }
            if (root.lockTries < 2) {
                root.lockTries++;
                R.SessionActions.run("lock");
            } else {
                lockClientCheck.running = true;
            }
        }
    }

    Process {
        id: lockClientCheck

        command: ["pgrep", "-f", "lock_shell\\.qml"]
        onExited: code => {
            if (code === 0 && root.locking)
                root.close(true);
        }
    }

    Process {
        id: markerProc
    }

    Process {
        id: chimeProc

        command: ["pw-play", "--volume", "0.7", Qt.resolvedUrl("../breaks/chime.wav").toString().replace(/^file:\/\//, "")]
    }

    // A committed break that outlived the shell (crash, reload): lock now.
    Process {
        id: crashCheck

        command: ["test", "-e", root.marker]
        onExited: code => {
            if (code !== 0)
                return;
            R.SessionActions.run("lock");
            root.submap("reset");
            markerProc.command = ["rm", "-f", root.marker];
            markerProc.running = true;
        }
    }

    // Exit 0 while a microphone (not a monitor source, such as the bar's
    // visualiser) is being captured, or a camera device is open.
    Process {
        id: callCheck

        command: ["bash", "-c", "mon=$(pactl list short sources 2>/dev/null | awk '$2 ~ /\\.monitor$/ {print $1}' | tr '\\n' ' ');"
            + " pactl list short source-outputs 2>/dev/null | awk -v m=\" $mon \" 'index(m, \" \" $2 \" \") == 0 {f=1} END {exit !f}' && exit 0;"
            + " fuser -s /dev/video* 2>/dev/null"]
        onExited: code => {
            root.inCall = code === 0;
            root.callCheckedAt = Date.now();
        }
    }

    // Clocks survive a shell reload; the time the shell was gone counts as away.
    FileView {
        id: clockFile

        path: `${Paths.state}/breaks.json`
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.eyesClock = d.eyesClock ?? 0;
                root.moveClock = d.moveClock ?? 0;
                root.naturalBreak((Date.now() - (d.savedAt ?? 0)) / 1000);
            } catch (e) {}
        }
    }

    FileView {
        path: `${Paths.config}/breaks.json`
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: err => {
            if (err === FileViewError.FileNotFound)
                writeAdapter();
        }

        JsonAdapter {
            id: settingsAdapter

            // Eye breaks: every eyesEvery minutes of screen time, look away for eyesFor seconds.
            property bool eyesEnabled: true
            property real eyesEvery: 20
            property real eyesFor: 20
            // Movement breaks: every moveEvery minutes, moveFor minutes away from the desk.
            property bool moveEnabled: true
            property real moveEvery: 50
            property real moveFor: 10
            // Seconds a movement break can be skipped or snoozed without locking.
            property int graceSec: 20
            property real snoozeMin: 5
            // A card one minute before a movement break.
            property bool headsUp: true
            property bool postponeInCalls: true
            property bool postponeFullscreen: true
            // A soft bell when a break's timer runs out (not on Skip or Snooze).
            property bool chime: true
        }
    }
}
