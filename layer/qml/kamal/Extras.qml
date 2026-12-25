pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../components/misc"
import "../services"
import "services" as Kamal
import "breaks"

// This machine's additions to Caelestia, created once per session from the
// primary screen's Scene (qml/Scene.qml): the break reminders (their clocks,
// screens and shortcuts), the display memory behind the utilities panel's
// display toggles, and the Dark-mode toggle's return to Sun mode. Shortcuts are routes of Ryoku's surface bus, as upstream's
// are here: bind a chord to `qs -c shell ipc call shell openSurface "" 'caelestia#<name>'`.
Scope {
    id: root

    Component.onCompleted: {
        Kamal.Breaks.init();
        // Display memory: give a reconnected monitor its own resolution and scale back.
        Kamal.Displays.start();
        // A Dark-mode toggle made under Sun mode hands Sun back at the next
        // sunrise or sunset, even if the utilities panel is never opened.
        Kamal.QuickActions.checkOverride();
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen

            required property ShellScreen modelData

            BreakScreen {
                screen: perScreen.modelData
            }

            BreakHeadsUp {
                screen: perScreen.modelData
            }
        }
    }

    // Super+Shift+B (~/.config/hypr/user.lua): take a movement break now.
    CustomShortcut {
        name: "breaknow"
        description: "Take a movement break now"
        onPressed: Kamal.Breaks.startNow("movement")
    }

    // Super+Shift+K: open the utilities panel and search for wireless displays;
    // pressed again, close it.
    CustomShortcut {
        name: "wirelessdisplay"
        description: "Show the screen on a wireless display"
        onPressed: {
            const screen = Quickshell.screens.find(s => s.name === Hypr.focusedMonitor?.name) ?? Quickshell.screens[0];
            const state = screen ? ShellState.forScreen(screen) : null;
            if (!state)
                return;
            state.utilities = !state.utilities;
            if (state.utilities)
                Kamal.WirelessDisplay.scan();
        }
    }

    // `qs -c shell ipc call breaks status`, `... start movement|eyes`, `... skip`, `... snooze`.
    IpcHandler {
        function start(kind: string): void {
            Kamal.Breaks.startNow(kind);
        }
        function skip(): void {
            Kamal.Breaks.skip();
        }
        function snooze(): void {
            Kamal.Breaks.snooze();
        }
        function status(): string {
            return Kamal.Breaks.status();
        }

        target: "breaks"
    }
}
