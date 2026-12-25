pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../utils"
import "../../port/hyprland"

// State and actions behind the utilities panel's display toggles (mirror /
// extend, external 1x / 2x), plus a per-display memory of the external
// screens' resolution and scale.
//
// Every change goes through Ryoku's ryoku-monitor, which owns monitors.lua and
// monitors-applied.json, so the panel, Super+P and Ryoku Settings > Displays
// never disagree. ryoku-monitor itself only remembers the last layout for the
// whole set of connected screens; the memory here is keyed by each external
// display's hardware identity, so a monitor gets its own resolution and scale
// back whatever else is plugged in. Mirroring is not remembered: a saved mirror
// of the laptop panel fights the lid handling (fixes/README.md, fix 14).
Singleton {
    id: root

    // `ryoku-monitor list`, with each output's exact refresh rate from hyprctl.
    property var monitors: []
    // Saved named profiles (Ryoku Settings) that match the connected screens.
    property bool profileMatches: false
    // hardware id -> { scale, mode, label }
    property var memory: ({})

    readonly property var internal: monitors.find(m => root.isInternal(m.name) && !m.disabled) ?? null
    readonly property var externals: monitors.filter(m => !root.isInternal(m.name) && !root.isVirtual(m.name) && !m.disabled)
    readonly property bool hasExternal: externals.length > 0
    readonly property bool mirrored: monitors.some(m => m.mirror && m.mirror !== "none")
    // The screen the zoom toggle acts on: the focused external, else the first.
    readonly property var target: externals.find(m => m.focused) ?? externals[0] ?? null
    readonly property real targetScale: target?.scale ?? 1
    readonly property string targetLabel: target ? (target.model || target.name) : ""

    readonly property bool busy: action.running || restore.running
    readonly property bool canMirror: !busy && (mirrored || (internal !== null && hasExternal))
    readonly property bool canZoom: !busy && !mirrored && target !== null

    property bool started
    property bool memoryReady
    property string appliedText
    property bool restoreAfterRefresh
    property int restoreRetries

    function start(): void {
        if (started)
            return;
        started = true;
        // At login the external may still be on a DPI guess or a fallback mode.
        scheduleRestore();
    }

    function isInternal(name: string): bool {
        return /^(eDP|LVDS|DSI)-/.test(name);
    }

    // The screen a wireless display extends onto (cast/kamal-cast): not a cabled
    // monitor, so it gets no toggles and no memory.
    function isVirtual(name: string): bool {
        return name.startsWith("HEADLESS-");
    }

    function refresh(): void {
        if (lister.running)
            lister.queued = true;
        else
            lister.running = true;
    }

    // Mirror the laptop panel onto every other screen, or put the extended
    // layout from before the mirror back.
    function toggleMirror(): void {
        if (!canMirror)
            return;
        if (mirrored)
            run(["ryoku-monitor", "extend"]);
        else
            run(["ryoku-monitor", "mirror", internal.name]);
    }

    // Switch the external screen between 1x and 2x, and remember it for that display.
    function toggleZoom(): void {
        if (!canZoom)
            return;
        const scale = target.scale > 1.01 ? 1 : 2;
        const mode = modeOf(target);
        remember(target, scale, mode);
        run(["ryoku-monitor", "apply", JSON.stringify(layoutWith({
                [target.name]: {
                    scale,
                    mode
                }
            }))]);
    }

    function run(cmd: list<string>): void {
        action.command = cmd;
        action.running = true;
    }

    // ── layout building ─────────────────────────────────────────────────────

    // "1920x1080@60.00" for an output's live mode: the advertised mode with the
    // same size whose refresh is nearest the live one.
    function modeOf(m: var): string {
        return closestMode(m, m.width, m.height, m.refreshExact ?? m.refresh) ?? `${m.width}x${m.height}@${(m.refreshExact ?? m.refresh).toFixed(2)}`;
    }

    function closestMode(m: var, w: int, h: int, hz: real): var {
        let best = null;
        let bestDiff = Infinity;
        for (const s of m.modes ?? []) {
            const p = parseMode(s);
            if (!p || p.w !== w || p.h !== h)
                continue;
            const d = Math.abs(p.hz - hz);
            if (d < bestDiff) {
                bestDiff = d;
                best = `${p.w}x${p.h}@${p.hz.toFixed(2)}`;
            }
        }
        return best;
    }

    function parseMode(s: string): var {
        const r = /^(\d+)x(\d+)@([\d.]+)/.exec(s ?? "");
        return r ? {
            w: parseInt(r[1]),
            h: parseInt(r[2]),
            hz: parseFloat(r[3])
        } : null;
    }

    // Logical (scaled) size of an output at a given mode and scale.
    function logical(m: var, w: int, h: int, scale: real): var {
        const swap = (m.transform ?? 0) % 2 === 1;
        return {
            w: Math.round((swap ? h : w) / scale),
            h: Math.round((swap ? w : h) / scale)
        };
    }

    // The full live layout in ryoku-monitor's spec shape, with `changes`
    // ({ output: { scale, mode } }) applied. A changed external is moved to sit
    // flush against the laptop panel on the side it was on, since its logical
    // size changes with its scale or resolution.
    function layoutWith(changes: var): var {
        const anchor = internal;
        return monitors.map(m => {
            const spec = {
                output: m.name,
                id: m.id,
                mode: m.disabled ? "preferred" : modeOf(m),
                position: `${m.x}x${m.y}`,
                scale: m.scale,
                transform: m.transform ?? 0,
                vrr: m.vrr ?? 0,
                mirror: m.mirror && m.mirror !== "none" ? m.mirror : "",
                cm: m.cm ?? "srgb",
                sdrbrightness: m.sdrbrightness ?? 1,
                disabled: m.disabled
            };
            const c = changes[m.name];
            if (!c || m.disabled)
                return spec;
            const p = parseMode(c.mode) ?? {
                w: m.width,
                h: m.height
            };
            spec.mode = c.mode ?? spec.mode;
            spec.scale = c.scale ?? spec.scale;
            if (anchor && anchor.name !== m.name) {
                const a = logical(anchor, anchor.width, anchor.height, anchor.scale);
                const old = logical(m, m.width, m.height, m.scale);
                const now = logical(m, p.w, p.h, spec.scale);
                let x = m.x;
                let y = m.y;
                if (m.x + old.w <= anchor.x)
                    x = anchor.x - now.w;
                else if (m.x >= anchor.x + a.w)
                    x = anchor.x + a.w;
                else if (m.y + old.h <= anchor.y)
                    y = anchor.y - now.h;
                else if (m.y >= anchor.y + a.h)
                    y = anchor.y + a.h;
                else
                    x = anchor.x + a.w;
                spec.position = `${x}x${y}`;
            }
            return spec;
        });
    }

    // ── per-display memory ──────────────────────────────────────────────────

    function remember(m: var, scale: real, mode: string): void {
        if (!m?.id || isInternal(m.name))
            return;
        const prev = memory[m.id];
        if (prev && Math.abs(prev.scale - scale) < 0.01 && prev.mode === mode)
            return;
        const next = Object.assign({}, memory);
        next[m.id] = {
            scale,
            mode,
            label: m.description || m.name
        };
        memory = next;
        store.setText(JSON.stringify(next, null, 2) + "\n");
    }

    // Learn from every `ryoku-monitor apply`, so a resolution or scale chosen
    // in Ryoku Settings > Displays is remembered for that display too.
    function learnApplied(text: string): void {
        if (!text)
            return;
        let applied;
        try {
            applied = JSON.parse(text);
        } catch (e) {
            return;
        }
        for (const s of applied?.monitors ?? []) {
            if (!s.id || s.disabled || (s.mirror && s.mirror !== "none") || isInternal(s.output ?? "") || isVirtual(s.output ?? ""))
                continue;
            if (!parseMode(s.mode))
                continue;
            remember({
                id: s.id,
                name: s.output,
                description: memory[s.id]?.label ?? s.id.split("|").filter(x => x).join(" ")
            }, s.scale ?? 1, s.mode);
        }
    }

    function scheduleRestore(): void {
        restoreRetries = 0;
        restoreTimer.restart();
    }

    // Give each connected external its remembered resolution and scale, then
    // let ryoku-monitor re-assert any mode the link came up below.
    function doRestore(): void {
        if (mirrored || profileMatches || !hasExternal)
            return;
        if (restore.running || action.running) {
            restoreTimer.restart();
            return;
        }
        const changes = {};
        let waiting = false;
        for (const m of externals) {
            const want = memory[m.id];
            if (!want)
                continue;
            const p = parseMode(want.mode);
            if (!p)
                continue;
            const mode = closestMode(m, p.w, p.h, p.hz);
            if (!mode) {
                // The link may still be training and advertising only fallbacks.
                waiting = true;
                continue;
            }
            const live = parseMode(modeOf(m));
            const sameMode = live && live.w === p.w && live.h === p.h && Math.abs(live.hz - p.hz) < 1;
            if (!sameMode || Math.abs(m.scale - want.scale) > 0.01)
                changes[m.name] = {
                    mode,
                    scale: want.scale
                };
        }
        const json = Object.keys(changes).length ? JSON.stringify(layoutWith(changes)) : "";
        restore.command = ["sh", "-c", '[ -n "$1" ] && ryoku-monitor apply "$1"; ryoku-monitor settle', "sh", json];
        restore.running = true;
        if (waiting && restoreRetries < 3) {
            restoreRetries++;
            restoreTimer.restart();
        }
    }

    Component.onCompleted: refresh()

    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent): void {
            const n = event.name;
            if (n === "monitoradded")
                root.scheduleRestore();
            else if (n === "monitorremoved" || n === "configreloaded")
                root.refresh();
        }
    }

    // Hyprland's own hotplug hook runs `ryoku-monitor autoscale` (recall the
    // saved layout or scale by DPI). Wait for it before restoring on top.
    Timer {
        id: restoreTimer

        interval: 3000
        onTriggered: waitAutoscale.running = true
    }

    Process {
        id: waitAutoscale

        command: ["sh", "-c", "for i in $(seq 1 20); do pgrep -f 'ryoku-monito[r] (autoscale|apply|load|extend|mirror|settle)' >/dev/null || exit 0; sleep 1; done"]
        onExited: {
            root.restoreAfterRefresh = true;
            root.refresh();
        }
    }

    Process {
        id: lister

        property bool queued

        command: ["sh", "-c", "ryoku-monitor list; hyprctl monitors all -j | jq -c .; ryoku-monitor profiles | jq -c ."]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                try {
                    const list = JSON.parse(lines[0]);
                    let exact = {};
                    try {
                        for (const h of JSON.parse(lines[1]))
                            exact[h.name] = h.refreshRate;
                    } catch (e) {}
                    for (const m of list)
                        m.refreshExact = exact[m.name] ?? m.refresh;
                    root.monitors = list;
                } catch (e) {
                    return;
                }
                try {
                    root.profileMatches = JSON.parse(lines[2]).some(p => p.matches);
                } catch (e) {
                    root.profileMatches = false;
                }
            }
        }
        onExited: {
            if (queued) {
                queued = false;
                running = true;
                return;
            }
            if (root.restoreAfterRefresh) {
                root.restoreAfterRefresh = false;
                root.doRestore();
            }
        }
    }

    Process {
        id: action

        onExited: root.refresh()
    }

    Process {
        id: restore

        onExited: root.refresh()
    }

    FileView {
        id: store

        path: `${Paths.state}/displays.json`
        printErrors: false
        onLoaded: {
            try {
                root.memory = JSON.parse(text()) ?? {};
            } catch (e) {
                root.memory = {};
            }
            root.memoryReady = true;
            root.learnApplied(root.appliedText);
        }
        onLoadFailed: {
            root.memoryReady = true;
            root.learnApplied(root.appliedText);
        }
    }

    FileView {
        id: applied

        path: `${Quickshell.env("XDG_CONFIG_HOME") || `${Paths.home}/.config`}/ryoku/monitors-applied.json`
        watchChanges: true
        onFileChanged: {
            reload();
            root.refresh();
        }
        onLoaded: {
            root.appliedText = text();
            if (root.memoryReady)
                root.learnApplied(root.appliedText);
        }
    }
}
