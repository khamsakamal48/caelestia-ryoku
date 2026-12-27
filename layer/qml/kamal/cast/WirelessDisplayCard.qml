pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import "../../components"
import "../../components/controls"
import "../../services"
import "../services"

// The utilities panel's Wireless display card: search for Miracast displays,
// click one to mirror or extend onto it, stop.
StyledRect {
    id: root

    readonly property bool active: WirelessDisplay.active
    readonly property bool busy: WirelessDisplay.searching || WirelessDisplay.stopping || WirelessDisplay.phase === "connecting"
    readonly property bool showList: !active && !WirelessDisplay.searching && WirelessDisplay.displays.length > 0
    readonly property real nonAnimHeight: WirelessDisplay.available ? layout.implicitHeight + Tokens.padding.large * 2 : 0

    readonly property string subtitle: {
        const w = WirelessDisplay;
        if (w.stopping)
            return Tr.tr("Disconnecting…");
        if (w.phase === "connecting")
            return Tr.tr("Connecting to %1. Accept on the TV if it asks").arg(w.displayName);
        if (w.phase === "casting")
            return w.mode === "extend" ? Tr.tr("Extended onto %1").arg(w.displayName) : Tr.tr("Mirrored on %1").arg(w.displayName);
        if (w.searching)
            return Tr.tr("Searching for displays…");
        if (w.searchError)
            return w.searchError;
        if (w.phase === "failed")
            return w.message;
        if (w.searched && w.displays.length === 0)
            return Tr.tr("Nothing found. Open Screen Share or Screen Mirroring on the TV, then search again");
        return showList ? Tr.tr("Choose a display") : Tr.tr("Show your screen on a TV");
    }

    implicitHeight: nonAnimHeight

    radius: Tokens.rounding.large
    color: Colours.tPalette.m3surfaceContainer
    clip: true

    ColumnLayout {
        id: layout

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spacing.medium

            StyledRect {
                implicitWidth: implicitHeight
                implicitHeight: icon.implicitHeight + Tokens.padding.large

                radius: Tokens.rounding.full
                color: root.active ? Colours.palette.m3secondary : Colours.palette.m3secondaryContainer

                MaterialIcon {
                    id: icon

                    anchors.centerIn: parent
                    text: WirelessDisplay.phase === "casting" ? "cast_connected" : "cast"
                    color: root.active ? Colours.palette.m3onSecondary : Colours.palette.m3onSecondaryContainer
                    fontStyle: Tokens.font.icon.large
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: Tr.tr("Wireless display")
                    font: Tokens.font.body.medium
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.subtitle
                    color: WirelessDisplay.phase === "failed" || WirelessDisplay.searchError ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    wrapMode: Text.WordWrap
                }
            }

            CircularIndicator {
                visible: root.busy
                running: root.busy
                implicitSize: action.implicitHeight * 0.7
            }

            TextButton {
                id: action

                visible: !WirelessDisplay.searching && !WirelessDisplay.stopping
                text: root.active ? (WirelessDisplay.phase === "casting" ? Tr.tr("Stop") : Tr.tr("Cancel")) : Tr.tr("Search")
                type: root.active ? TextButton.Filled : TextButton.Tonal
                isRound: true
                onClicked: root.active ? WirelessDisplay.stop() : WirelessDisplay.scan()
            }
        }

        StyledText {
            Layout.fillWidth: true
            visible: WirelessDisplay.phase === "casting" && WirelessDisplay.slowNet
            text: Tr.tr("Internet will be slow while casting: the TV and your Wi-Fi are on different channels")
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.body.small
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.showList
            spacing: Tokens.spacing.small

            ModeButton {
                text: Tr.tr("Mirror")
                checked: !WirelessDisplay.extend
                onClicked: WirelessDisplay.extend = false
            }

            ModeButton {
                text: Tr.tr("Extend")
                checked: WirelessDisplay.extend
                onClicked: WirelessDisplay.extend = true
            }
        }

        Repeater {
            model: root.showList ? WirelessDisplay.displays : []

            StyledRect {
                id: display

                required property var modelData

                Layout.fillWidth: true
                implicitHeight: row.implicitHeight + Tokens.padding.medium * 2
                radius: Tokens.rounding.medium
                color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 2)

                StateLayer {
                    onClicked: WirelessDisplay.connect(display.modelData)
                }

                RowLayout {
                    id: row

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Tokens.padding.large
                    spacing: Tokens.spacing.medium

                    MaterialIcon {
                        text: "tv"
                        color: Colours.palette.m3onSurfaceVariant
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: display.modelData.name
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            visible: !display.modelData.ready
                            text: Tr.tr("Open its screen-share mode first")
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.body.small
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }

    Behavior on implicitHeight {
        Anim {}
    }

    component ModeButton: TextButton {
        Layout.fillWidth: true
        // The choice lives in the service, so a click never toggles it off.
        type: TextButton.Tonal
        isToggle: false
        activeColour: Colours.palette.m3secondary
        inactiveColour: Colours.palette.m3secondaryContainer
    }
}
