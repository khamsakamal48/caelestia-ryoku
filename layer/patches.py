# Edits to the official Caelestia port, applied by build-subshell.py after the
# rename. Each is (file under the item, exact old text, new text); the old text
# must occur exactly once, so a changed official file fails the build instead
# of being patched wrongly. "@ITEM_ID@" in the new text becomes the item id.
#
# Bump LAYER_VERSION for a release you want to name; the build also appends a
# content hash, so every change installs as a new version anyway.
LAYER_VERSION = "1"

# The head of a notification's close and copy buttons; the icon line after it
# tells the two apart.
_NOTIF_BTN = (
    "        fillWidth: root.notif.%s.length === 0\n"
    "        inactiveColour: root.fillColour\n"
    "        inactiveOnColour: root.buttonTextColour\n")

PATCHES = [
    # ── identity: scheme presets belong to this item, not the official one ──
    ("qml/port/state/SchemePresets.qml",
     'Ryoku.Shells.item("caelestia")', 'Ryoku.Shells.item("@ITEM_ID@")'),
    ("qml/port/state/SchemePresets.qml",
     'look?.item === "caelestia"', 'look?.item === "@ITEM_ID@"'),
    ("qml/port/scheme/Colours.qml",
     '["ryoku-shell", "shells", "apply", "caelestia", preset.id]',
     '["ryoku-shell", "shells", "apply", "@ITEM_ID@", preset.id]'),

    # ── tray: Ryoku's tray daemon (R.Tray), not Quickshell's SystemTray ──
    # Ryoku's watcher announces items as ":1.x" but withdraws them as
    # ":1.x/StatusNotifierItem", which Quickshell's host never matches, so quit
    # apps leave stale icons. Models hold item services; delegates look the live
    # item up, so a republish updates in place. bar.tray.iconSubs keeps working.
    ("qml/modules/bar/components/Tray.qml",
     "import Quickshell.Services.SystemTray\n", "import shell.services as R\n"),
    ("qml/modules/bar/components/Tray.qml",
     "values: SystemTray.items.values.filter(i => i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id))",
     'values: R.Tray.items.filter(i => i.status !== "Passive" && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id)).map(i => i.service)'),
    ("qml/modules/bar/components/TrayItem.qml",
     "import Quickshell.Services.SystemTray\n", "import Quickshell\nimport shell.services as R\n"),
    ("qml/modules/bar/components/TrayItem.qml",
     "    required property SystemTrayItem modelData\n",
     "    required property string modelData // the item's service\n"
     "    readonly property var item: R.Tray.items.find(i => i.service === modelData) ?? null\n"),
    ("qml/modules/bar/components/TrayItem.qml",
     "            modelData.activate();\n        else\n            modelData.secondaryActivate();",
     "            R.Tray.activate(root.modelData);\n        else\n"
     "            R.Tray.send(\"tray.secondaryActivate\", {\n                service: root.modelData\n            });"),
    ("qml/modules/bar/components/TrayItem.qml",
     "Icons.getTrayIcon(root.modelData.id, root.modelData.icon)",
     "Icons.getTrayIcon(root.item?.id ?? \"\", root.item?.iconPath ? `file://${root.item.iconPath}` : Quickshell.iconPath(root.item?.iconName ?? \"\", true))"),
    ("qml/modules/bar/popouts/Content.qml",
     "import Quickshell.Services.SystemTray\n", "import shell.services as R\nimport \"../../../kamal/tray\"\n"),
    ("qml/modules/bar/popouts/Content.qml",
     "SystemTray.items.values.filter(i => i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id)).reduce((acc, item, i) => {\n        acc[item.id] = i;",
     "R.Tray.items.filter(i => i.status !== \"Passive\" && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id)).reduce((acc, item, i) => {\n        acc[item.service] = i;"),
    ("qml/modules/bar/popouts/Content.qml",
     "values: SystemTray.items.values.filter(i => i.hasMenu && i.status !== Status.Passive && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id))",
     "values: R.Tray.items.filter(i => (i.menu?.children?.length ?? 0) > 0 && i.status !== \"Passive\" && !GlobalConfig.bar.tray.hiddenIcons.includes(i.id)).map(i => i.service)"),
    ("qml/modules/bar/popouts/Content.qml",
     "                required property SystemTrayItem modelData\n\n                name: `traymenu${root.trayItemsToIndices[modelData.id]}`",
     "                required property string modelData // the item's service\n\n                name: `traymenu${root.trayItemsToIndices[modelData]}`"),
    ("qml/modules/bar/popouts/Content.qml",
     "                    TrayMenu {\n                        popouts: root.popouts\n                        trayItem: trayMenu.modelData.menu // qmllint disable incompatible-type\n",
     "                    DaemonTrayMenu {\n                        popouts: root.popouts\n                        service: trayMenu.modelData\n"),
    # ── Controls drawer: Ryoku's Controls inside Caelestia's frame ──
    # Ryoku's Super+Escape (route `sidebar-left`) reaches this item's sidebar
    # contribution (qml/components/sidebar/kcaelestia-controls), which sets
    # screenState.controls; the drawer (qml/kamal/controls) hosts Ryoku's
    # SidebarChrome on the right border, so Ryoku's own window never opens.
    ("qml/components/ScreenState.qml",
     "    property bool sidebar\n",
     "    property bool sidebar\n    property bool controls // kamal: Ryoku Controls drawer\n"),
    ("qml/modules/drawers/Panels.qml",
     'import "../utilities/toasts" as Toasts\n',
     'import "../utilities/toasts" as Toasts\nimport "../../kamal/controls" as KamalControls\n'),
    ("qml/modules/drawers/Panels.qml",
     "    readonly property alias sidebar: sidebar\n",
     "    readonly property alias sidebar: sidebar\n    readonly property alias controls: controls\n"),
    ("qml/modules/drawers/Panels.qml",
     "        anchors.topMargin: -notifications.anchors.topMargin\n    }\n}",
     "        anchors.topMargin: -notifications.anchors.topMargin\n    }\n\n"
     "    KamalControls.ControlsDrawer {\n        id: controls\n\n"
     "        screen: root.screen\n        screenState: root.screenState\n\n"
     "        anchors.verticalCenter: parent.verticalCenter\n        anchors.right: parent.right\n    }\n}"),
    ("qml/modules/drawers/ContentWindow.qml",
     "WlrLayershell.keyboardFocus: screenState.launcher || (screenState.session && !screenState.sessionHovered) ?",
     "WlrLayershell.keyboardFocus: screenState.launcher || screenState.controls || (screenState.session && !screenState.sessionHovered) ?"),
    ("qml/modules/drawers/ContentWindow.qml",
     "|| (s.sidebar && conf.sidebar.enabled))\n                return true;",
     "|| (s.sidebar && conf.sidebar.enabled) || s.controls)\n                return true;"),
    ("qml/modules/drawers/ContentWindow.qml",
     "            root.screenState.sidebar = false;\n            root.screenState.dashboard = false;\n            panels.popouts.hasCurrent = false;",
     "            root.screenState.sidebar = false;\n            root.screenState.controls = false;\n            root.screenState.dashboard = false;\n            panels.popouts.hasCurrent = false;"),
    ("qml/modules/drawers/PanelBlobs.qml",
     "    readonly property alias notifications: notifsBg\n",
     "    readonly property alias notifications: notifsBg\n    readonly property alias controls: controlsBg\n"),
    ("qml/modules/drawers/PanelBlobs.qml",
     "    PanelBg {\n        id: notifsBg\n",
     "    PanelBg {\n        id: controlsBg\n\n        panel: root.panels.controls\n        deformAmount: 0.05\n    }\n\n"
     "    PanelBg {\n        id: notifsBg\n"),
    ("qml/modules/drawers/ContentWindow.qml",
     "            osd.transform: Matrix4x4 {\n                matrix: blobs.osd.deformMatrix\n            }\n",
     "            osd.transform: Matrix4x4 {\n                matrix: blobs.osd.deformMatrix\n            }\n"
     "            controls.transform: Matrix4x4 {\n                matrix: blobs.controls.deformMatrix\n            }\n"),
    ("qml/modules/drawers/Regions.qml",
     "    R {\n        panel: root.panels.notifications\n",
     "    R {\n        panel: root.panels.controls\n        x: root.win.width - width\n"
     "        width: panel.width * (1 - root.panels.controls.offsetScale) + root.borderThickness\n    }\n\n"
     "    R {\n        panel: root.panels.notifications\n"),
    ("qml/Scene.qml",
     'import "services" as CaelestiaServices\n',
     'import "services" as CaelestiaServices\nimport "kamal" as Kamal\n'),
    ("qml/Scene.qml",
     "        state.sidebar = false;\n        state.dashboard = false;\n        state.utilities = false;\n    }",
     "        state.sidebar = false;\n        state.dashboard = false;\n        state.utilities = false;\n        state.controls = false;\n    }"),
    ("qml/Scene.qml",
     "            Port.RyokuDaemon {}\n",
     "            Port.RyokuDaemon {}\n            Kamal.Extras {}\n"),

    # ── utilities panel: extra quick toggles (kamal/services) with hover tips ──
    # Dark mode, night light, airplane, mirror/zoom (only with an external
    # display) and "take a break" are appended after the configured toggles.
    # The other light/dark switches take the same path as the quick toggle, so
    # none of them turns Ryoku's Sun or Automatic mode off for good.
    ("qml/modules/nexus/pages/WallpaperAndStyle.qml", 'import "../common"\n',
     'import "../common"\nimport "../../../kamal/services" as Kamal\n'),
    ("qml/modules/nexus/pages/WallpaperAndStyle.qml",
     'Colours.setMode(checked ? ColoursImpl.Dark : ColoursImpl.Light)', 'Kamal.QuickActions.requestMode(checked ? "dark" : "light")'),
    ("qml/modules/launcher/services/Actions.qml", 'import "../../../utils"\n',
     'import "../../../utils"\nimport "../../../kamal/services" as Kamal\n'),
    ("qml/modules/launcher/services/Actions.qml",
     'Colours.setMode(command[1] === "light" ? ColoursImpl.Light : ColoursImpl.Dark)', "Kamal.QuickActions.requestMode(command[1])"),
    ("qml/modules/utilities/cards/Toggles.qml", 'import "../../bar/popouts" as BarPopouts\n',
     'import "../../bar/popouts" as BarPopouts\nimport "../../../kamal/services"\nimport shell.services as R\n'),
    ("qml/modules/utilities/cards/Toggles.qml",
     "            seenIds.add(item.id);\n            return true;\n        });\n    }",
     "            seenIds.add(item.id);\n            return true;\n        }).concat([\"darkMode\", \"nightLight\", \"airplane\", \"mirror\", \"zoom\", \"breaks\"].filter(id => !seenIds.has(id) && ((id !== \"mirror\" && id !== \"zoom\") || Displays.hasExternal)).map(id => ({\n                id,\n                enabled: true\n            })));\n    }"),
    ("qml/modules/utilities/cards/Toggles.qml",
     "    color: Colours.tPalette.surfaceContainer\n",
     "    color: Colours.tPalette.surfaceContainer\n\n    onVisibleChanged: if (visible) Displays.refresh()\n    Component.onCompleted: Displays.refresh()\n"),
    ("qml/modules/utilities/cards/Toggles.qml", 'icon: "vpn_key"', 'icon: "vpn_lock"'),
    ("qml/modules/utilities/cards/Toggles.qml",
     "                DelegateChoice {\n                    roleValue: \"vpn\"",
     "                DelegateChoice {\n                    roleValue: \"darkMode\"\n                    delegate: Toggle {\n                        icon: QuickActions.dark ? \"dark_mode\" : \"light_mode\"\n                        checked: QuickActions.dark\n                        onClicked: QuickActions.toggleDark()\n                    }\n                }\n"
     "                DelegateChoice {\n                    roleValue: \"nightLight\"\n                    delegate: Toggle {\n                        icon: \"wb_incandescent\"\n                        checked: R.Toggles.nightOn\n                        onClicked: R.Toggles.toggleNight()\n                    }\n                }\n"
     "                DelegateChoice {\n                    roleValue: \"airplane\"\n                    delegate: Toggle {\n                        icon: \"flight\"\n                        checked: QuickActions.airplane\n                        onClicked: QuickActions.toggleAirplane()\n                    }\n                }\n"
     "                DelegateChoice {\n                    roleValue: \"mirror\"\n                    delegate: Toggle {\n                        icon: \"screen_share\"\n                        checked: Displays.mirrored\n                        enabled: Displays.canMirror\n                        onClicked: Displays.toggleMirror()\n                    }\n                }\n"
     "                DelegateChoice {\n                    roleValue: \"zoom\"\n                    delegate: Toggle {\n                        icon: \"zoom_in\"\n                        checked: Displays.targetScale > 1.01\n                        enabled: Displays.canZoom\n                        stateText: `${+Displays.targetScale.toFixed(2)}x`\n                        onClicked: Displays.toggleZoom()\n                    }\n                }\n"
     "                DelegateChoice {\n                    roleValue: \"vpn\""),
    ("qml/modules/utilities/cards/Toggles.qml",
     "    component Toggle: IconButton {\n        inactiveColour: Colours.layer(Colours.palette.surfaceContainerHighest, 2)\n        fillWidth: true\n        isToggle: true\n        isRound: true\n        shapeMorph: true\n    }",
     '    function tipFor(icon: string): var {\n        const tips = {\n            wifi: [Tr.tr("Wi-Fi"), Tr.tr("Turn the wireless radio on or off")],\n            bluetooth: [Tr.tr("Bluetooth"), Tr.tr("Turn the Bluetooth radio on or off")],\n            mic: [Tr.tr("Microphone"), Tr.tr("Mute or unmute the default input. Lit means live")],\n            settings: [Tr.tr("Settings"), Tr.tr("Open Nexus, Caelestia\'s settings")],\n            gamepad: [Tr.tr("Game mode"), Tr.tr("Strips animations, blur and gaps and tunes the system for low latency. Only on AC power")],\n            notifications_off: [Tr.tr("Do not disturb"), Tr.tr("Silence popups and sounds; notifications still collect in the sidebar")],\n            vpn_lock: [Tr.tr("VPN"), Tr.tr("Connect or disconnect %1").arg(VPN.active.displayName)],\n            dark_mode: [Tr.tr("Dark mode"), Tr.tr("Switch the whole desktop between light and dark. With Sun or Automatic on, only until the next sunrise or sunset")],\n            light_mode: [Tr.tr("Dark mode"), Tr.tr("Switch the whole desktop between light and dark. With Sun or Automatic on, only until the next sunrise or sunset")],\n            wb_incandescent: [Tr.tr("Night light"), Tr.tr("Warm the screen colour to ease eye strain at night")],\n            flight: [Tr.tr("Airplane mode"), Tr.tr("Turn Wi-Fi and Bluetooth off together, or back on")],\n            screen_share: [Tr.tr("Mirror displays"), Displays.mirrored ? Tr.tr("The laptop screen is shown on every display. Click to extend again") : Displays.internal ? Tr.tr("Show the laptop screen on the external display too, or extend back") : Tr.tr("Open the laptop lid to mirror its screen")],\n            zoom_in: [Tr.tr("Display zoom"), Displays.mirrored ? Tr.tr("Extend the displays first; a mirror copies the laptop screen") : Tr.tr("Make everything on %1 normal size (1x) or twice as big (2x). Remembered for this display").arg(Displays.targetLabel)]\n        };\n        return tips[icon] ?? [icon, ""];\n    }\n\n    component Toggle: IconButton {\n        id: tgl\n\n        readonly property var tipInfo: root.tipFor(icon)\n        property string stateText\n        readonly property string tipState: stateText || (isToggle ? (checked ? Tr.tr("On") : Tr.tr("Off")) : "")\n        property bool tipShown\n\n        function placeTip(): void {\n            const p = root.mapFromItem(tgl, tgl.width / 2, 0);\n            tip.x = Math.max(0, Math.min(root.width - tip.width, p.x - tip.width / 2));\n            tip.y = p.y - tip.height - Tokens.spacing.small;\n        }\n\n        inactiveColour: Colours.layer(Colours.palette.surfaceContainerHighest, 2)\n        fillWidth: true\n        isToggle: true\n        isRound: true\n        shapeMorph: true\n\n        HoverHandler {\n            id: hover\n\n            onHoveredChanged: {\n                if (!hovered)\n                    tgl.tipShown = false;\n            }\n        }\n\n        Timer {\n            interval: 450\n            running: hover.hovered\n            onTriggered: {\n                tgl.tipShown = true;\n                tgl.placeTip();\n            }\n        }\n\n        StyledRect {\n            id: tip\n\n            parent: root\n            visible: tgl.tipShown\n            z: 1000\n            width: 220\n            height: tipText.implicitHeight + Tokens.padding.medium * 2\n            radius: Tokens.rounding.small\n            color: Colours.palette.inverseSurface\n\n            Column {\n                id: tipText\n\n                x: Tokens.padding.large\n                y: Tokens.padding.medium\n                width: parent.width - Tokens.padding.large * 2\n                spacing: 2\n\n                StyledText {\n                    width: parent.width\n                    text: tgl.tipState ? `${tgl.tipInfo[0]} · ${tgl.tipState}` : tgl.tipInfo[0]\n                    color: Colours.palette.inverseOnSurface\n                    font.weight: Font.Medium\n                    wrapMode: Text.WordWrap\n                }\n\n                StyledText {\n                    width: parent.width\n                    visible: text.length > 0\n                    text: tgl.tipInfo[1]\n                    color: Colours.palette.inverseOnSurface\n                    opacity: 0.8\n                    wrapMode: Text.WordWrap\n                }\n            }\n        }\n    }'),
    ("qml/modules/utilities/cards/Toggles.qml",
     '                DelegateChoice {\n                    roleValue: "vpn"\n',
     '                DelegateChoice {\n                    roleValue: "breaks"\n                    delegate: Toggle {\n'
     '                        icon: "self_improvement"\n                        inactiveOnColour: Colours.palette.onSurfaceVariant\n                        isToggle: false\n'
     '                        stateText: Breaks.settings.moveEnabled ? Tr.tr("next in %1").arg(Breaks.fmtIn(Breaks.nextMoveIn)) : Tr.tr("reminders off")\n'
     '                        onClicked: {\n                            root.screenState.utilities = false;\n                            Breaks.startNow("movement");\n                        }\n                    }\n                }\n'
     '                DelegateChoice {\n                    roleValue: "vpn"\n'),
    ("qml/modules/utilities/cards/Toggles.qml",
     '.arg(Displays.targetLabel)]\n        };',
     '.arg(Displays.targetLabel)],\n            self_improvement: [Tr.tr("Take a break"), Tr.tr("Start a movement break now. The screen locks when it ends")],\n            smart_display: [Tr.tr("Animated wallpaper"), Tr.tr("Play or pause a video or GIF wallpaper (also on the lock screen). Paused saves power")]\n        };'),
    ("qml/modules/utilities/Content.qml",
     "            id: toggles\n\n            Layout.fillWidth: true\n",
     "            id: toggles\n\n            Layout.fillWidth: true\n            z: 2 // kamal: toggle tips overlap the recorder card\n"),
    # Keep awake: say when the machine will not sleep even with the switch off,
    # and pick up a sleep block started outside the two panels.
    ("qml/modules/utilities/cards/IdleInhibit.qml", 'import "../../../port/state"\n',
     'import "../../../port/state"\nimport "../../../kamal/services"\n'),
    ("qml/modules/utilities/cards/IdleInhibit.qml",
     "    color: Colours.tPalette.surfaceContainer\n    clip: true\n",
     "    color: Colours.tPalette.surfaceContainer\n    clip: true\n\n    onVisibleChanged: if (visible) KeepAwake.refresh()\n    Component.onCompleted: KeepAwake.refresh()\n"),
    ("qml/modules/utilities/cards/IdleInhibit.qml",
     ': Tr.trCtx("Normal power management", "idle inhibitor")',
     ': KeepAwake.neverSleeps ? (UPower.onBattery ? Tr.tr("Won\'t sleep on battery") : Tr.tr("Won\'t sleep while plugged in")) : Tr.trCtx("Normal power management", "idle inhibitor")'),
    ("qml/modules/utilities/cards/IdleInhibit.qml", "import QtQuick.Layouts\n",
     "import QtQuick.Layouts\nimport Quickshell.Services.UPower\n"),
    # The wireless display (Miracast) card, between the recorder and the toggles.
    ("qml/modules/utilities/Content.qml", 'import "cards"\n',
     'import "cards"\nimport "../../kamal/cast"\nimport "../../kamal/services"\n'),
    ("qml/modules/utilities/Content.qml",
     "(toggles.active ? 1 : 0)\n", "(toggles.active ? 1 : 0) + (WirelessDisplay.available ? 1 : 0) // kamal: + the wireless display card\n"),
    ("qml/modules/utilities/Content.qml",
     "((toggles.item as Toggles)?.implicitHeight ?? 0) +", "((toggles.item as Toggles)?.implicitHeight ?? 0) + wireless.nonAnimHeight +"),
    ("qml/modules/utilities/Content.qml",
     "        Loader {\n            id: toggles\n",
     "        WirelessDisplayCard {\n            id: wireless\n\n            Layout.fillWidth: true\n            visible: WirelessDisplay.available\n        }\n\n        Loader {\n            id: toggles\n"),
    ("qml/modules/utilities/cards/Record.qml",
     'text: Tr.tr("Screen recorder")\n                    font: Tokens.font.body.medium\n                    elide: Text.ElideRight\n',
     'text: Tr.tr("Screen recorder")\n                    font: Tokens.font.body.medium\n                    wrapMode: Text.WordWrap\n'),

    # ── sidebar: hovering the top-right edge opens it, as 1.x always did ──
    # The official port defaults this off; Nexus' "Show on hover" still turns it off.
    # GlobalConfig.qml is generated from the header, so both change together.
    ("data/source/plugin/Config/sidebarconfig.hpp",
     "CONFIG_PROPERTY(bool, showOnHover, false)", "CONFIG_PROPERTY(bool, showOnHover, true)"),
    ("qml/config/GlobalConfig.qml",
     'property bool showOnHover: root._v(["sidebar", "showOnHover"], false)',
     'property bool showOnHover: root._v(["sidebar", "showOnHover"], true)'),

    # ── notifications: the freedesktop "default" action ──
    # Apps (kitty, browsers, chat clients) send a "default" action with no
    # label, meant to run when the notification itself is clicked. The port
    # draws it as an empty pill and only runs actions on click behind the hidden
    # notifs.actionOnClick setting. Clicking a popup now runs "default" and
    # dismisses it; "default" is no longer drawn as a button. A closed group
    # answers for its newest notification. The rows, cards and swipe area are
    # shared by the popups, the drawer and the lock screen, so a row only
    # reports the click ("activated") and the popups and the drawer act on it.
    ("qml/port/models/NotifData.qml",
     "    property var actions: []\n",
     "    property var actions: []\n"
     "    readonly property var defaultAction: actions.find(a => a.identifier === \"default\") ?? null // kamal\n"
     "    readonly property var buttonActions: actions.filter(a => a.identifier !== \"default\") // kamal\n"),
    ("qml/components/widgets/notifs/NotifActions.qml",
     "        model: root.notif.actions\n",
     "        model: root.notif.buttonActions\n"),
    ("qml/components/widgets/notifs/NotifActions.qml",
     _NOTIF_BTN % "actions" + "        icon: \"close\"", _NOTIF_BTN % "buttonActions" + "        icon: \"close\""),
    ("qml/components/widgets/notifs/NotifActions.qml",
     _NOTIF_BTN % "actions" + "        icon: copyTimer", _NOTIF_BTN % "buttonActions" + "        icon: copyTimer"),
    ("qml/components/widgets/notifs/NotifSwipeArea.qml",
     "    property bool hoveringLink\n",
     "    property bool hoveringLink\n    property bool clickable // kamal\n"),
    ("qml/components/widgets/notifs/NotifSwipeArea.qml",
     "pressedButtons === Qt.LeftButton ? Qt.ClosedHandCursor : undefined",
     "pressedButtons === Qt.LeftButton ? Qt.ClosedHandCursor : clickable ? Qt.PointingHandCursor : undefined"),
    ("qml/components/widgets/notifs/NotifGroupList.qml",
     "    signal linkActivated(notif: NotifData)\n",
     "    signal linkActivated(notif: NotifData)\n"
     "    signal activated(notif: NotifData) // kamal\n"
     "    property bool clickable // kamal\n"),
    ("qml/components/widgets/notifs/NotifGroupList.qml",
     "            hoveringLink: !!notifInner.body?.hoveredLink\n",
     "            hoveringLink: !!notifInner.body?.hoveredLink\n"
     "            clickable: root.clickable || !!modelData.defaultAction\n"),
    ("qml/components/widgets/notifs/NotifGroupList.qml",
     "                if (GlobalConfig.notifs.actionOnClick && event.button === Qt.LeftButton && !dragged)\n"
     "                    modelData.invokeDefaultAction();\n",
     "                if (event.button === Qt.LeftButton && !dragged)\n"
     "                    root.activated(modelData);\n"),
    ("qml/components/widgets/notifs/NotifGroupCard.qml",
     "    signal linkActivated(notif: NotifData)\n",
     "    signal linkActivated(notif: NotifData)\n"
     "    signal activated(notif: NotifData) // kamal\n"
     "    property bool clickable // kamal\n"),
    ("qml/components/widgets/notifs/NotifGroupCard.qml",
     "                onLinkActivated: notif => root.linkActivated(notif)\n",
     "                onLinkActivated: notif => root.linkActivated(notif)\n"
     "                clickable: root.clickable\n"
     "                onActivated: notif => root.activated(notif)\n"),
    ("qml/modules/notifications/Content.qml",
     "        function holdPopups(): void {\n",
     "        function activate(n: NotifData): void { // kamal\n"
     "            if (n?.defaultAction) {\n"
     "                n.defaultAction.invoke();\n"
     "                popups.dismiss(n);\n"
     "            } else if (GlobalConfig.notifs.actionOnClick) {\n"
     "                n?.invokeDefaultAction();\n"
     "            }\n"
     "        }\n\n"
     "        function holdPopups(): void {\n"),
    ("qml/modules/notifications/Content.qml",
     "                expanded: wrapper.expanded\n\n",
     "                expanded: wrapper.expanded\n"
     "                clickable: (card.single || !wrapper.expanded) && !!card.notifs[0]?.defaultAction\n\n"),
    ("qml/modules/notifications/Content.qml",
     "                    if (GlobalConfig.notifs.actionOnClick && event.button === Qt.LeftButton && !dragged && card.single)\n"
     "                        card.notifs[0].invokeDefaultAction();\n",
     "                    if (event.button === Qt.LeftButton && !dragged && (card.single || !wrapper.expanded))\n"
     "                        wrapper.activate(card.notifs[0] ?? null);\n"),
    ("qml/modules/notifications/Content.qml",
     "                    onLinkActivated: notif => popups.dismiss(notif)\n",
     "                    onLinkActivated: notif => popups.dismiss(notif)\n"
     "                    onActivated: notif => wrapper.activate(notif)\n"),

    # ── notification drawer: click a notification to go to its app ──
    # A row runs the app's "default" action when it has one, and focuses the
    # app's window (workspace and all), preferring one whose title matches the
    # notification's summary, then closes the drawer.
    # Upstream's dispatcher shim has no window focus; add it (Wm brings the workspace along).
    ("qml/port/hyprland/Hyprland.qml",
     "        case \"focus\":\n            const step",
     "        case \"focus\":\n            if (client) {\n                Wm.focusWindow(client.wmId);\n                break;\n            }\n            const step"),
    ("qml/modules/sidebar/NotifDockList.qml",
     "    onViewportAdjustNeeded: d => {\n",
     "    function goToApp(n: NotifData): void { // kamal\n"
     "        if (!n)\n"
     "            return;\n"
     "        const def = n.defaultAction;\n"
     "        const app = n.appName.toLowerCase();\n"
     "        const summary = n.summary.toLowerCase();\n"
     "        def?.invoke();\n"
     "        const wins = Hypr.toplevels.values.filter(w => app && String(w.lastIpcObject?.class ?? \"\").toLowerCase() === app);\n"
     "        const win = wins.find(w => summary && String(w.title ?? \"\").toLowerCase().includes(summary)) ?? wins.find(w => !w.activated) ?? wins[0];\n"
     "        if (win)\n"
     "            Hypr.dispatch(`hl.dsp.focus({ window = \"address:0x${win.address}\" })`);\n"
     "        if (win || def)\n"
     "            root.screenState.sidebar = false;\n"
     "    }\n\n"
     "    onViewportAdjustNeeded: d => {\n"),
    ("qml/modules/sidebar/NotifDockList.qml",
     "            onDismissed: closeAll()\n",
     "            onDismissed: closeAll()\n"
     "            clickable: card.single || !expanded\n"
     "            onClicked: event => {\n"
     "                if (event.button === Qt.LeftButton && !dragged && (card.single || !expanded))\n"
     "                    root.goToApp(card.notifs[0] ?? null);\n"
     "            }\n"),
    ("qml/modules/sidebar/NotifDockList.qml",
     "                onLinkActivated: root.screenState.sidebar = false\n",
     "                onLinkActivated: root.screenState.sidebar = false\n"
     "                clickable: true\n"
     "                onActivated: notif => root.goToApp(notif)\n"),

    # ── VPN: openvpn3's browser login returns before the tunnel is up ──
    # Keep polling the status (2 s, up to 90 s; 5 min for an openvpn3 login) after a
    # successful connect command.
    ("qml/services/VPN.qml",
     "    readonly property bool connecting: connectProc.running || connectPending\n",
     "    readonly property bool connecting: connectProc.running || connectPending || connectPollTimer.running\n"),
    ("qml/services/VPN.qml",
     "            Qt.callLater(() => {\n                if (root.status.state === \"needs-auth\")\n                    return;\n",
     "            Qt.callLater(() => {\n                if (exitCode === 0) {\n                    root.connectPollsLeft = root.active.tracksSession ? 150 : 45;\n                    connectPollTimer.restart();\n                }\n                if (root.status.state === \"needs-auth\")\n                    return;\n"),
    ("qml/services/VPN.qml",
     "    Timer {\n        id: statusCheckTimer\n",
     "    property int connectPollsLeft: 0\n\n    Timer {\n        id: connectPollTimer\n\n        interval: 2000\n        repeat: true\n        onTriggered: {\n            if (root.connected || root.connectPollsLeft <= 0) {\n                stop();\n                // An abandoned login would block the next attempt.\n                if (!root.connected && root.active.tracksSession)\n                    disconnectProc.exec(root.active.disconnectCmd);\n                return;\n            }\n            root.connectPollsLeft--;\n            root.checkStatus();\n        }\n    }\n\n    Timer {\n        id: statusCheckTimer\n"),

    # openvpn3 provider (added by kamal/nexus/ImportVpnRow.qml): `interface` holds the profile name.
    ('qml/services/VPN.qml',
     '[wireguardAdapter, warpAdapter, netbirdAdapter, tailscaleAdapter]',
     '[wireguardAdapter, warpAdapter, netbirdAdapter, tailscaleAdapter, openvpn3Adapter]'),
    ('qml/services/VPN.qml',
     '            connectHint: adapter ? adapter.connectHint : null,\n',
     '            connectHint: adapter ? adapter.connectHint : null,\n            tracksSession: adapter ? adapter.tracksSession : false,\n'),
    ('qml/services/VPN.qml',
     '        property var connectHint\n',
     '        property var connectHint\n        // The status command also sees a login in progress (state "connecting").\n        property bool tracksSession\n'),
    ('qml/services/VPN.qml',
     '    Adapter {\n        id: warpAdapter\n',
     '    Adapter {\n        id: openvpn3Adapter\n\n        name: "openvpn3"\n        display: iface => iface\n        // In the foreground openvpn3 opens the browser login itself, then exits; with\n        // --background it never does. It ignores SIGTERM at a password prompt, hence -k.\n        connectCmd: iface => ["timeout", "-k", "2", "75", "openvpn3", "session-start", "--config", iface, "--timeout", "60"]\n        disconnectCmd: iface => ["openvpn3", "session-manage", "--disconnect", "--config", iface]\n        statusCmd: ["openvpn3", "sessions-list"]\n        parse: out => root.parseOpenvpn3Status(out, root.active.interface)\n        tracksSession: true\n    }\n\n    Adapter {\n        id: warpAdapter\n'),
    ('qml/services/VPN.qml',
     '    function parseWarpServer(output: string): string {\n',
     '    function parseOpenvpn3Status(output: string, profile: string): var {\n        const field = (text, name) => text.match(new RegExp(`${name}:[ \\\\t]*([^\\\\n]*)`))?.[1].trim() ?? "";\n        const session = output.split(/^-{10,}$/m).find(s => field(s, "Config name").split(" ")[0] === profile);\n        const connected = session ? field(session, "Status").includes("Client connected") : false;\n        // Set only when openvpn3 could not open the browser itself.\n        const authUrl = session && !connected ? status.authUrl : "";\n        return {\n            connected: connected,\n            state: connected ? "connected" : authUrl ? "needs-auth" : session ? "connecting" : "disconnected",\n            reason: authUrl ? Tr.mark("Authentication required") : "",\n            authUrl: authUrl,\n            server: "",\n            device: session ? field(session, "Device").replace(/[^\\w.-].*/, "") : ""\n        };\n    }\n\n    function parseWarpServer(output: string): string {\n'),
    ('qml/services/VPN.qml',
     '        const iface = active.interface;\n        if (iface.length > 0) {\n',
     '        const iface = status.device || active.interface;\n        if (iface.length > 0) {\n'),
    ('qml/services/VPN.qml',
     '        // A fresh status is authoritative; drop any in-flight connect/disconnect wait.\n',
     '        // The session is gone: the login failed or was refused.\n        if (active.tracksSession && newStatus.state === "disconnected")\n            connectPollTimer.stop();\n\n        // A fresh status is authoritative; drop any in-flight connect/disconnect wait.\n'),
    ('qml/services/VPN.qml',
     '                    root.reportConnectFailure(Tr.tr("Could not connect to %1").arg(root.active.displayName));\n',
     '                    if (root.active.tracksSession)\n                        disconnectProc.exec(root.active.disconnectCmd); // or the half-open session blocks a retry\n                    root.reportConnectFailure(Tr.tr("Could not connect to %1").arg(root.active.displayName));\n'),
    ('qml/services/VPN.qml',
     '    Process {\n        id: connectProc\n',
     "    Process {\n        id: connectProc\n\n        // At end of input openvpn3's password prompt loops forever; an open pipe just waits.\n        stdinEnabled: true\n"),
    ('qml/modules/nexus/pages/network/AddVpnPage.qml',
     'import "../../common"\n',
     'import "../../common"\nimport "../../../../kamal/nexus"\n'),
    ('qml/modules/nexus/pages/network/AddVpnPage.qml',
     '        StyledText {\n            Layout.fillWidth: true\n            Layout.leftMargin: Tokens.padding.small\n',
     '        ImportVpnRow {\n            visible: !root.editing\n            onImported: root.nState.closeSubPage()\n        }\n\n        StyledText {\n            Layout.fillWidth: true\n            Layout.leftMargin: Tokens.padding.small\n'),
    ('qml/modules/nexus/pages/panels/UtilitiesPanel.qml',
     'import "../../common"\n',
     'import "../../common"\nimport "../../../../services"\n'),
    ('qml/modules/nexus/pages/panels/UtilitiesPanel.qml',
     '            subtext: Tr.tr("Connect or disconnect the VPN")\n',
     '            subtext: VPN.providers.length > 0 ? Tr.tr("Connect or disconnect the VPN") : Tr.tr("No VPN yet. Add one, or import an .ovpn file, in Network > Add provider")\n'),

    # ── file pickers opened from the settings overlay ──
    # The overlay sits above every window and closes on an outside click, taking the picker
    # with it. While a picker is open, put the overlay behind windows and let go of the grab.
    ('qml/port/state/RuntimeState.qml',
     '    property bool syncing: false\n',
     '    property bool syncing: false\n    property int openFileDialogs: 0\n'),
    ('qml/components/filedialog/FileDialog.qml',
     'import "../../port/scheme"\n',
     'import "../../port/scheme"\nimport "../../port/state"\n'),
    ('qml/components/filedialog/FileDialog.qml',
     '        Component.onCompleted: {\n            if (dState.save) {\n',
     '        Component.onDestruction: RuntimeState.openFileDialogs--\n        Component.onCompleted: {\n            RuntimeState.openFileDialogs++;\n            if (dState.save) {\n'),
    ('qml/modules/bar/popouts/Wrapper.qml',
     'import "../../../services"\n',
     'import "../../../services"\nimport "../../../port/state"\n'),
    ('qml/modules/bar/popouts/Wrapper.qml',
     '        active: root.isDetached\n',
     '        active: root.isDetached && RuntimeState.openFileDialogs === 0\n'),
    ('qml/modules/drawers/ContentWindow.qml',
     '    WlrLayershell.layer: (fsTransitionProg',
     '    WlrLayershell.layer: RuntimeState.openFileDialogs > 0 ? WlrLayer.Bottom : (fsTransitionProg'),

    # ── notifications over the settings overlay and the dashboard, not cut off by them ──
    ('qml/modules/drawers/Panels.qml',
     '        id: notifications\n',
     '        id: notifications\n\n        z: 1\n'),

    # ── dashboard: Performance tab stutter ──
    # Slide the graph for as long as a sample really lasts, or it stops and waits.
    ('qml/port/services/NetworkUsage.qml',
     '    readonly property int historyLength: 30\n',
     '    readonly property int historyLength: 30\n    readonly property int samplePeriod: Ryoku.Sysinfo.monitor.samplePeriodMs\n'),
    ('qml/modules/dashboard/performance/NetworkCard.qml',
     'duration: GlobalConfig.dashboard.resourceUpdateInterval',
     'duration: NetworkUsage.samplePeriod'),
    # Digits differ in width, so each new reading resized (and animated) the whole dashboard.
    ('qml/modules/dashboard/performance/MemoryCard.qml',
     '            Layout.alignment: Qt.AlignHCenter\n            text: Units.formatKibUsage(Memory.used, Memory.total)\n            font: Tokens.font.body.medium\n',
     '            id: usageText\n\n            Layout.alignment: Qt.AlignHCenter\n            Layout.preferredWidth: Math.ceil(widest.advanceWidth) + 1\n            horizontalAlignment: Text.AlignHCenter\n            text: Units.formatKibUsage(Memory.used, Memory.total)\n            font: Tokens.font.body.medium\n\n            TextMetrics {\n                id: widest\n\n                font: usageText.font\n                text: usageText.text.replace(/\\d/g, "0")\n            }\n'),

    # ── dashboard: AI usage tab + tile, full-name badge; Nexus: Breaks page, mascot row ──
    ('qml/modules/dashboard/Dash.qml',
     'import "dash"\n',
     'import "dash"\nimport "../../kamal/dashboard"\nimport "../../kamal/services"\n'),
    ('qml/modules/dashboard/dash/User.qml',
     'import "../../../utils"\n',
     'import "../../../utils"\nimport "../../../kamal/services"\n'),
    ('qml/modules/dashboard/Content.qml',
     'import "../../components/filedialog"\n',
     'import "../../components/filedialog"\nimport "../../kamal/dashboard"\nimport "../../kamal/services"\n'),
    # Compact ("5 hrs. 2 min.") so the uptime beside the photo is not cut off.
    ('qml/utils/SysInfo.qml',
     'root.uptimeShort = parts.slice(0, 2).join(sep);',
     'root.uptimeShort = days > 0 ? `${days} ${days === 1 ? "day" : "days"} ${hours} ${hours === 1 ? "hr." : "hrs."}` : hours > 0 ? `${hours} ${hours === 1 ? "hr." : "hrs."} ${minutes} min.` : `${minutes} min.`;'),
    ('qml/modules/nexus/pages/panels/DashboardPanel.qml',
     'import "../../common"\n',
     'import "../../common"\nimport "../../../../components/controls"\nimport "../../../../kamal/nexus"\nimport "../../../../kamal/services"\n'),
    ('qml/modules/nexus/PageCompRegistry.qml',
     'import "pages/panels/taskbar"\n',
     'import "pages/panels/taskbar"\nimport "../../kamal/nexus"\n'),
    ('qml/modules/nexus/pages/PanelsPage.qml',
     '            onClicked: root.nState.openSubPage(4)\n        }\n',
     '            onClicked: root.nState.openSubPage(4)\n        }\n\n        SessionMascotRow {}\n'),
    ('qml/modules/nexus/pages/PanelsPage.qml',
     'import "../common"\n',
     'import "../common"\nimport "../../../kamal/nexus"\n'),
    ('qml/modules/dashboard/dash/Media.qml',
     '\n    AnimatedImage {\n        id: bongocat\n\n        anchors.top: controls.bottom\n        anchors.bottom: parent.bottom\n        anchors.left: parent.left\n        anchors.right: parent.right\n        anchors.topMargin: Tokens.spacing.small\n        anchors.bottomMargin: Tokens.padding.large\n        anchors.margins: Tokens.padding.extraLargeIncreased\n\n        playing: Players.active?.isPlaying ?? false\n        speed: Audio.beatTracker.bpm / Config.general.mediaGifSpeedAdjustment\n        source: Paths.absolutePath(Config.paths.mediaGif)\n        asynchronous: true\n        fillMode: AnimatedImage.PreserveAspectFit\n    }\n',
     ''),
    ('qml/modules/dashboard/dash/Media.qml',
     '        anchors.top: parent.top\n        anchors.left: parent.left\n        anchors.right: parent.right\n        anchors.margins: Tokens.padding.medium + root.arcCoverGap + prog.thickness\n        implicitHeight: width\n',
     '        // Shrinks to leave room for the title, album, artist and controls when the card is short.\n        readonly property real inset: Tokens.padding.medium + root.arcCoverGap + prog.thickness\n\n        anchors.top: parent.top\n        anchors.horizontalCenter: parent.horizontalCenter\n        anchors.topMargin: inset\n        implicitWidth: Math.min(root.width - inset * 2, root.height - inset - title.implicitHeight - album.implicitHeight - artist.implicitHeight - controls.implicitHeight - Tokens.spacing.medium * 2 - Tokens.spacing.small * 2 - Tokens.padding.large * 2)\n        implicitHeight: implicitWidth\n'),
    ('qml/modules/dashboard/Dash.qml',
     '    Rect {\n        Layout.row: 0\n        Layout.column: 5\n        Layout.rowSpan: 2\n        Layout.preferredWidth: media.implicitWidth\n        Layout.fillHeight: true\n\n        radius: Tokens.rounding.extraLarge * 2\n\n        Media {\n            id: media\n        }\n    }\n\n',
     '    // Media above, Claude usage below it, in one column.\n    ColumnLayout {\n        Layout.row: 0\n        Layout.column: 5\n        Layout.rowSpan: 2\n        Layout.preferredWidth: media.implicitWidth\n        Layout.fillHeight: true\n        spacing: root.rowSpacing\n\n        Rect {\n            Layout.fillWidth: true\n            Layout.fillHeight: true\n\n            radius: Tokens.rounding.extraLarge * 1.5\n\n            Media {\n                id: media\n            }\n        }\n\n        Rect {\n            visible: AiUsage.settings.showTile\n            Layout.fillWidth: true\n            Layout.preferredHeight: aiUsage.implicitHeight\n\n            radius: Tokens.rounding.extraLarge\n\n            AiUsageTile {\n                id: aiUsage\n\n                anchors.fill: parent\n            }\n        }\n    }\n\n'),
    ('qml/modules/dashboard/dash/User.qml',
     'text: "select_window"',
     'text: AiUsage.settings.showFullName ? "person" : "select_window"'),
    ('qml/modules/dashboard/dash/User.qml',
     'text: SysInfo.wm + "..."',
     'text: AiUsage.settings.showFullName ? Account.fullName : SysInfo.wm + "..."'),
    ('qml/modules/nexus/pages/panels/DashboardPanel.qml',
     '        ToggleRow {\n            last: true\n            text: Tr.tr("Show clock seconds")\n            subtext: Tr.tr("Display seconds for the clock in the main panel")\n            checked: Config.dashboard.showClockSeconds\n            onToggled: GlobalConfig.dashboard.showClockSeconds = checked\n        }\n',
     '        ToggleRow {\n            text: Tr.tr("Show clock seconds")\n            subtext: Tr.tr("Display seconds for the clock in the main panel")\n            checked: Config.dashboard.showClockSeconds\n            onToggled: GlobalConfig.dashboard.showClockSeconds = checked\n        }\n\n        ToggleRow {\n            text: Tr.tr("Show full name")\n            subtext: Tr.tr("Beside your photo, show your name instead of the window manager")\n            checked: AiUsage.settings.showFullName\n            onToggled: AiUsage.settings.showFullName = checked\n        }\n\n        TextFieldRow {\n            last: true\n            label: Tr.tr("Your name")\n            subtext: Tr.tr("Leave empty to use your account\'s name")\n            value: AiUsage.settings.fullName\n            placeholderText: Account.fullName\n            onEditingFinished: v => AiUsage.settings.fullName = v.trim()\n        }\n'),
    ('qml/modules/nexus/pages/panels/DashboardPanel.qml',
     '        ToggleRow {\n            last: true\n            text: Tr.tr("Weather")\n            checked: Config.dashboard.showWeather\n',
     '        ToggleRow {\n            text: Tr.tr("Weather")\n            checked: Config.dashboard.showWeather\n'),
    ('qml/modules/nexus/pages/panels/DashboardPanel.qml',
     '            onToggled: GlobalConfig.dashboard.showWeather = checked\n        }\n',
     '            onToggled: GlobalConfig.dashboard.showWeather = checked\n        }\n\n        ToggleRow {\n            last: true\n            text: Tr.tr("AI usage")\n            subtext: Tr.tr("Claude plan limits and daily tokens, locally or through a proxy")\n            checked: AiUsage.settings.showTab\n            onToggled: AiUsage.settings.showTab = checked\n        }\n'),
    ('qml/modules/nexus/pages/panels/DashboardPanel.qml',
     '        // Behaviour\n',
     '        // AI usage\n        SectionHeader {\n            text: Tr.tr("AI usage")\n        }\n\n        SelectRow {\n            first: true\n            label: Tr.tr("Source")\n            subtext: AiUsage.useDario ? Tr.tr("Every account in the proxy\'s pool") : Tr.tr("This machine\'s Claude Code login")\n            menuItems: [localSource, darioSource]\n            active: AiUsage.useDario ? darioSource : localSource\n            onSelected: item => AiUsage.settings.source = item.value\n\n            MenuItem {\n                id: localSource\n\n                text: Tr.tr("Claude Code")\n                icon: "computer"\n                value: "local"\n            }\n\n            MenuItem {\n                id: darioSource\n\n                text: Tr.tr("Proxy")\n                icon: "hub"\n                value: "dario"\n            }\n        }\n\n        StepperRow {\n            visible: !AiUsage.useDario\n            label: Tr.tr("Refresh interval")\n            subtext: Tr.tr("Minutes between automatic refreshes")\n            value: AiUsage.settings.localInterval\n            from: 1\n            to: 60\n            onMoved: v => AiUsage.settings.localInterval = v\n        }\n\n        TextFieldRow {\n            visible: AiUsage.useDario\n            label: Tr.tr("Proxy URL")\n            subtext: AiUsage.darioError ? Tr.tr("Last read: %1").arg(AiUsage.darioError) : Tr.tr("Where the proxy listens")\n            value: AiUsage.settings.darioUrl\n            placeholderText: "http://localhost:3456"\n            onEditingFinished: v => AiUsage.settings.darioUrl = v.trim()\n        }\n\n        TextFieldRow {\n            visible: AiUsage.useDario\n            label: Tr.tr("Token")\n            subtext: Tr.tr("The proxy\'s DARIO_API_KEY; empty for an unkeyed proxy")\n            value: AiUsage.settings.darioToken\n            placeholderText: Tr.tr("API key")\n            field.echoMode: TextInput.Password\n            onEditingFinished: v => AiUsage.settings.darioToken = v.trim()\n        }\n\n        ToggleRow {\n            visible: AiUsage.useDario\n            text: Tr.tr("Pool activity")\n            subtext: Tr.tr("Last hour\'s requests, cache hits, burn rate and API value")\n            checked: AiUsage.settings.showPoolStats\n            onToggled: AiUsage.settings.showPoolStats = checked\n        }\n\n        ToggleRow {\n            visible: AiUsage.useDario\n            text: Tr.tr("Accounts")\n            subtext: Tr.tr("Each account\'s 5-hour and weekly use; hover for its email")\n            checked: AiUsage.settings.showAccounts\n            onToggled: AiUsage.settings.showAccounts = checked\n        }\n\n        SelectRow {\n            visible: AiUsage.useDario && AiUsage.settings.showAccounts\n            label: Tr.tr("Sort accounts")\n            subtext: AiUsage.settings.accountSort === "headroom" ? Tr.tr("Most room left first, by the higher of 5-hour and weekly use") : AiUsage.settings.accountSort === "requests" ? Tr.tr("Most requests first: the account in use now leads") : Tr.tr("A to Z by the name shown")\n            menuItems: [nameSort, headroomSort, requestsSort]\n            active: AiUsage.settings.accountSort === "headroom" ? headroomSort : AiUsage.settings.accountSort === "requests" ? requestsSort : nameSort\n            onSelected: item => AiUsage.settings.accountSort = item.value\n\n            MenuItem {\n                id: nameSort\n\n                text: Tr.tr("Name")\n                icon: "sort_by_alpha"\n                value: "name"\n            }\n\n            MenuItem {\n                id: headroomSort\n\n                text: Tr.tr("Most headroom")\n                icon: "battery_full"\n                value: "headroom"\n            }\n\n            MenuItem {\n                id: requestsSort\n\n                text: Tr.tr("Most requests")\n                icon: "trending_up"\n                value: "requests"\n            }\n        }\n\n        ToggleRow {\n            text: Tr.tr("5-hour session")\n            subtext: Tr.tr("Usage of the rolling 5-hour limit")\n            checked: AiUsage.settings.showSession\n            onToggled: AiUsage.settings.showSession = checked\n        }\n\n        ToggleRow {\n            text: Tr.tr("Weekly limit")\n            subtext: Tr.tr("Usage of the 7-day plan limit")\n            checked: AiUsage.settings.showWeekly\n            onToggled: AiUsage.settings.showWeekly = checked\n        }\n\n        ToggleRow {\n            text: Tr.tr("Last 7 days")\n            subtext: Tr.tr("Tokens spent each day; hover a day for its total")\n            checked: AiUsage.settings.showDaily\n            onToggled: AiUsage.settings.showDaily = checked\n        }\n\n        ToggleRow {\n            text: Tr.tr("Reset countdown")\n            subtext: Tr.tr("Time until each limit resets; hover for the exact time")\n            checked: AiUsage.settings.showCountdown\n            onToggled: AiUsage.settings.showCountdown = checked\n        }\n\n        ToggleRow {\n            text: Tr.tr("Dashboard tile")\n            subtext: Tr.tr("5-hour and weekly usage as rings under the media player")\n            checked: AiUsage.settings.showTile\n            onToggled: AiUsage.settings.showTile = checked\n        }\n\n        StepperRow {\n            last: true\n            label: Tr.tr("Warning threshold")\n            subtext: Tr.tr("Percent used at which a limit turns red")\n            value: AiUsage.settings.warnThreshold\n            from: 10\n            to: 100\n            stepSize: 5\n            onMoved: v => AiUsage.settings.warnThreshold = v\n        }\n\n        DarioAccountNames {}\n\n        // Behaviour\n'),
    ('qml/modules/dashboard/Content.qml',
     '                enabled: Config.dashboard.showWeather\n            }\n',
     '                enabled: Config.dashboard.showWeather\n            },\n            {\n                component: aiUsageComponent,\n                iconName: "smart_toy",\n                text: Tr.tr("AI usage"),\n                enabled: AiUsage.settings.showTab\n            }\n'),
    ('qml/modules/dashboard/Content.qml',
     '                WeatherTab {}\n            }\n',
     '                WeatherTab {}\n            }\n\n            Component {\n                id: aiUsageComponent\n\n                AiUsageTab {}\n            }\n'),
    ('qml/modules/nexus/PageRegistry.qml',
     '            description: Tr.tr("Poll intervals, lyrics backend"),\n            category: "shell"\n        },\n',
     '            description: Tr.tr("Poll intervals, lyrics backend"),\n            category: "shell"\n        },\n        {\n            label: Tr.tr("Breaks"),\n            icon: "self_improvement",\n            description: Tr.tr("Eye and movement break reminders"),\n            category: "shell"\n        },\n'),
    ('qml/modules/nexus/PageCompRegistry.qml',
     '                Component {\n                    NotificationsPage {}\n                }\n            }\n        },\n',
     '                Component {\n                    NotificationsPage {}\n                }\n            }\n        },\n        Component {\n            // Breaks\n            StackPage {\n                Component {\n                    BreaksPage {}\n                }\n            }\n        },\n'),
    # ── session: real hibernate; recordings folder from Ryoku's recorder ──
    ('qml/port/services/SessionManager.qml',
     '    function hibernate(): void {\n        suspend();\n    }',
     '    // kamal: hibernate for real where logind can (it needs a resume swap), else suspend.\n    // An Apple Silicon Mac cannot, whatever its swap looks like.\n'
     '    function hibernate(): void {\n        canHibernate.running = true;\n    }\n\n'
     '    Process {\n        id: canHibernate\n\n'
     '        command: ["sh", "-c", "! grep -qa apple, /proc/device-tree/compatible 2>/dev/null && busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate | grep -qE \'yes|challenge|inhibited\'"]\n'
     '        onExited: code => {\n            if (code === 0)\n                Quickshell.execDetached(["systemctl", "hibernate"]);\n            else\n                root.suspend();\n        }\n    }'),
    ('qml/port/services/SessionManager.qml',
     'import Quickshell\n', 'import Quickshell\nimport Quickshell.Io\n'),
    ('qml/config/LibConfig.qml',
     'import "../utils"\n',
     'import "../utils"\nimport Ryoku.Ui.Singletons as RUi\n'),
    ('qml/config/LibConfig.qml',
     'Quickshell.env("CAELESTIA_RECORDINGS_DIR") || `',
     'Quickshell.env("CAELESTIA_RECORDINGS_DIR") || RUi.Paths.recordingsDir || `'),

    # ── the item's own type test: Quickshell types our layer uses ──
    # JsonAdapter (Quickshell.Io) holds breaks.json / ai-usage.json; IdleMonitor
    # (Quickshell.Wayland) tells the break clocks you are away. Both ship with
    # Ryoku's Quickshell 0.3.2; the official port just never needed them.
    ("tests/test_native_api.py",
     "TransformWatcher Transition Translate Variants WlrKeyboardFocus WlrLayer WlrLayershell WrapperMouseArea\n",
     "TransformWatcher Transition Translate Variants WlrKeyboardFocus WlrLayer WlrLayershell WrapperMouseArea\n"
     "IdleMonitor JsonAdapter\n"),
]
