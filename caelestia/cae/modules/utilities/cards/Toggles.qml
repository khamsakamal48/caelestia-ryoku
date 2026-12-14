pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import shell.services as R
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import "../../../components"
import "../../../components/controls"
import "../../../services"
import "../../../modules/nexus"
import "../../../modules/bar/popouts" as BarPopouts
StyledRect {
    id: root

    required property ScreenState screenState
    required property BarPopouts.Wrapper popouts

    readonly property var quickToggles: {
        const seenIds = new Set();

        return Config.utilities.quickToggles.values.filter(item => {
            if (!item.enabled)
                return false;

            if (seenIds.has(item.id)) {
                return false;
            }

            if (item.id === "vpn") {
                return GlobalConfig.utilities.vpn.selectedProvider.length > 0;
            }

            seenIds.add(item.id);
            return true;
        }).concat(["vpn", "darkMode", "nightLight", "airplane", "mirror", "zoom", "breaks"].filter(id => !seenIds.has(id) && (id !== "vpn" || GlobalConfig.utilities.vpn.selectedProvider.length > 0) && ((id !== "mirror" && id !== "zoom") || Displays.hasExternal)).map(id => ({
                id,
                enabled: true
            })));
    }
    readonly property int splitIndex: Math.ceil(quickToggles.length / 2)
    readonly property bool needExtraRow: quickToggles.length > 6

    implicitHeight: layout.implicitHeight + Tokens.padding.extraLargeIncreased

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer

    onVisibleChanged: if (visible) Displays.refresh()
    Component.onCompleted: Displays.refresh()

    ColumnLayout {
        id: layout

        anchors.fill: parent
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        StyledText {
            text: Tr.tr("Quick toggles")
            font: Tokens.font.body.medium
        }

        QuickToggleRow {
            model: root.needExtraRow ? root.quickToggles.slice(0, root.splitIndex) : root.quickToggles
        }

        QuickToggleRow {
            visible: root.needExtraRow
            model: root.needExtraRow ? root.quickToggles.slice(root.splitIndex) : []
        }
    }

    component QuickToggleRow: ButtonRow {
        property alias model: repeater.model

        Layout.fillWidth: true
        spacing: Tokens.spacing.small

        Repeater {
            id: repeater

            delegate: DelegateChooser {
                role: "id"

                DelegateChoice {
                    roleValue: "wifi"
                    delegate: Toggle {
                        icon: "wifi"
                        checked: Nmcli.wifiEnabled
                        onClicked: Nmcli.toggleWifi()
                    }
                }
                DelegateChoice {
                    roleValue: "bluetooth"
                    delegate: Toggle {
                        icon: "bluetooth"
                        checked: Bluetooth.defaultAdapter?.enabled ?? false // qmllint disable unresolved-type
                        onClicked: {
                            const adapter = Bluetooth.defaultAdapter; // qmllint disable unresolved-type
                            if (adapter)
                                adapter.enabled = !adapter.enabled;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "mic"
                    delegate: Toggle {
                        icon: "mic"
                        checked: !Audio.sourceMuted
                        onClicked: {
                            const audio = Audio.source?.audio;
                            if (audio)
                                audio.muted = !audio.muted;
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "settings"
                    delegate: Toggle {
                        icon: "settings"
                        inactiveOnColour: Colours.palette.m3onSurfaceVariant
                        isToggle: false
                        onClicked: {
                            root.screenState.utilities = false;
                            WindowFactory.create();
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "gameMode"
                    delegate: Toggle {
                        icon: "gamepad"
                        checked: R.Toggles.gameMode
                        onClicked: R.Toggles.toggleGame()
                    }
                }
                DelegateChoice {
                    roleValue: "dnd"
                    delegate: Toggle {
                        icon: "notifications_off"
                        checked: Notifs.dnd
                        onClicked: Notifs.dnd = !Notifs.dnd
                    }
                }
                DelegateChoice {
                    roleValue: "darkMode"
                    delegate: Toggle {
                        icon: QuickActions.dark ? "dark_mode" : "light_mode"
                        checked: QuickActions.dark
                        onClicked: QuickActions.toggleDark()
                    }
                }
                DelegateChoice {
                    roleValue: "nightLight"
                    delegate: Toggle {
                        icon: "wb_incandescent"
                        checked: R.Toggles.nightOn
                        onClicked: R.Toggles.toggleNight()
                    }
                }
                DelegateChoice {
                    roleValue: "airplane"
                    delegate: Toggle {
                        icon: "flight"
                        checked: QuickActions.airplane
                        onClicked: QuickActions.toggleAirplane()
                    }
                }
                DelegateChoice {
                    roleValue: "mirror"
                    delegate: Toggle {
                        icon: "screen_share"
                        checked: Displays.mirrored
                        enabled: Displays.canMirror
                        onClicked: Displays.toggleMirror()
                    }
                }
                DelegateChoice {
                    roleValue: "zoom"
                    delegate: Toggle {
                        icon: "zoom_in"
                        checked: Displays.targetScale > 1.01
                        enabled: Displays.canZoom
                        stateText: `${+Displays.targetScale.toFixed(2)}x`
                        onClicked: Displays.toggleZoom()
                    }
                }
                DelegateChoice {
                    roleValue: "breaks"
                    delegate: Toggle {
                        icon: "self_improvement"
                        inactiveOnColour: Colours.palette.m3onSurfaceVariant
                        isToggle: false
                        stateText: Breaks.settings.moveEnabled ? Tr.tr("next in %1").arg(Breaks.fmtIn(Breaks.nextMoveIn)) : Tr.tr("reminders off")
                        onClicked: {
                            root.screenState.utilities = false;
                            Breaks.startNow("movement");
                        }
                    }
                }
                DelegateChoice {
                    roleValue: "vpn"
                    delegate: Toggle {
                        icon: "vpn_lock"
                        checked: VPN.connected && VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        enabled: !VPN.connecting && !VPN.disconnecting
                        isToggle: VPN.status.state !== "needs-auth" && VPN.status.state !== "error"
                        inactiveOnColour: Colours.palette.m3onSurfaceVariant
                        onClicked: VPN.toggle()
                    }
                }
            }
        }
    }

    function tipFor(icon: string): var {
        const tips = {
            wifi: [Tr.tr("Wi-Fi"), Tr.tr("Turn the wireless radio on or off")],
            bluetooth: [Tr.tr("Bluetooth"), Tr.tr("Turn the Bluetooth radio on or off")],
            mic: [Tr.tr("Microphone"), Tr.tr("Mute or unmute the default input. Lit means live")],
            settings: [Tr.tr("Settings"), Tr.tr("Open Nexus, Caelestia's settings")],
            gamepad: [Tr.tr("Game mode"), Tr.tr("Strips animations, blur and gaps and tunes the system for low latency. Only on AC power")],
            notifications_off: [Tr.tr("Do not disturb"), Tr.tr("Silence popups and sounds; notifications still collect in the sidebar")],
            vpn_lock: [Tr.tr("VPN"), Tr.tr("Connect or disconnect %1").arg(VPN.active.displayName)],
            dark_mode: [Tr.tr("Dark mode"), Tr.tr("Switch the whole desktop between light and dark")],
            light_mode: [Tr.tr("Dark mode"), Tr.tr("Switch the whole desktop between light and dark")],
            wb_incandescent: [Tr.tr("Night light"), Tr.tr("Warm the screen colour to ease eye strain at night")],
            flight: [Tr.tr("Airplane mode"), Tr.tr("Turn Wi-Fi and Bluetooth off together, or back on")],
            screen_share: [Tr.tr("Mirror displays"), Displays.mirrored ? Tr.tr("The laptop screen is shown on every display. Click to extend again") : Displays.internal ? Tr.tr("Show the laptop screen on the external display too, or extend back") : Tr.tr("Open the laptop lid to mirror its screen")],
            zoom_in: [Tr.tr("Display zoom"), Displays.mirrored ? Tr.tr("Extend the displays first; a mirror copies the laptop screen") : Tr.tr("Make everything on %1 normal size (1x) or twice as big (2x). Remembered for this display").arg(Displays.targetLabel)],
            self_improvement: [Tr.tr("Take a break"), Tr.tr("Start a movement break now. The screen locks when it ends")]
        };
        return tips[icon] ?? [icon, ""];
    }

    component Toggle: IconButton {
        id: tgl

        readonly property var tipInfo: root.tipFor(icon)
        property string stateText
        readonly property string tipState: stateText || (isToggle ? (checked ? Tr.tr("On") : Tr.tr("Off")) : "")
        property bool tipShown

        function placeTip(): void {
            const p = root.mapFromItem(tgl, tgl.width / 2, 0);
            tip.x = Math.max(0, Math.min(root.width - tip.width, p.x - tip.width / 2));
            tip.y = p.y - tip.height - Tokens.spacing.small;
        }

        inactiveColour: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)
        fillWidth: true
        isToggle: true
        isRound: true
        shapeMorph: true

        HoverHandler {
            id: hover

            onHoveredChanged: {
                if (!hovered)
                    tgl.tipShown = false;
            }
        }

        Timer {
            interval: 450
            running: hover.hovered
            onTriggered: {
                tgl.tipShown = true;
                tgl.placeTip();
            }
        }

        StyledRect {
            id: tip

            parent: root
            visible: tgl.tipShown
            z: 1000
            width: 220
            height: tipText.implicitHeight + Tokens.padding.medium * 2
            radius: Tokens.rounding.small
            color: Colours.palette.m3inverseSurface

            Column {
                id: tipText

                x: Tokens.padding.large
                y: Tokens.padding.medium
                width: parent.width - Tokens.padding.large * 2
                spacing: 2

                StyledText {
                    width: parent.width
                    text: tgl.tipState ? `${tgl.tipInfo[0]} · ${tgl.tipState}` : tgl.tipInfo[0]
                    color: Colours.palette.m3inverseOnSurface
                    font.weight: Font.Medium
                    wrapMode: Text.WordWrap
                }

                StyledText {
                    width: parent.width
                    visible: text.length > 0
                    text: tgl.tipInfo[1]
                    color: Colours.palette.m3inverseOnSurface
                    opacity: 0.8
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
