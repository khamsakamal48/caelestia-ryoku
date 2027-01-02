pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import "../../components"
import "../../components/controls"
import "../../services"
import "../services"

// A minute's notice before a movement break: a small card at the top of the
// focused screen with Start now, Snooze and Skip. It never takes the keyboard.
PanelWindow {
    id: win

    readonly property bool shown: Breaks.phase === "headsUp" && screen?.name === Hypr.focusedMonitor?.name

    visible: shown || card.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors.top: true
    // Plain numbers: Caelestia's Tokens need a screen, which the window itself sets.
    margins.top: 32
    implicitWidth: card.implicitWidth + 40
    implicitHeight: card.implicitHeight + 40

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "ryoku-caelestia-break-headsup"

    StyledRect {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        y: win.shown ? 20 : -height
        opacity: win.shown ? 1 : 0
        implicitWidth: row.implicitWidth + Tokens.padding.large * 2
        implicitHeight: row.implicitHeight + Tokens.padding.large * 2
        radius: Tokens.rounding.large
        color: Colours.tPalette.surfaceContainer

        Behavior on y {
            Anim {
                type: Anim.DefaultSpatial
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        RowLayout {
            id: row

            anchors.centerIn: parent
            spacing: Tokens.spacing.large

            StyledRect {
                implicitWidth: implicitHeight
                implicitHeight: icon.implicitHeight + Tokens.padding.medium * 2
                radius: Tokens.rounding.full
                color: Colours.palette.primaryContainer

                MaterialIcon {
                    id: icon

                    anchors.centerIn: parent
                    text: "directions_walk"
                    fill: 1
                    color: Colours.palette.onPrimaryContainer
                    fontStyle: Tokens.font.icon.large
                }
            }

            ColumnLayout {
                spacing: 0

                StyledText {
                    text: Tr.tr("Movement break in %1").arg(Breaks.fmt(Breaks.headsUpLeft))
                    color: Colours.palette.onSurface
                    font: Tokens.font.title.small
                }

                StyledText {
                    text: Tr.tr("%1 minutes away from the screen").arg(+Breaks.settings.moveFor)
                    color: Colours.palette.onSurfaceVariant
                    font: Tokens.font.body.small
                }
            }

            RowLayout {
                Layout.leftMargin: Tokens.spacing.medium
                spacing: Tokens.spacing.small

                TextButton {
                    type: TextButton.Filled
                    text: Tr.tr("Start now")
                    onClicked: Breaks.startNow("movement")
                }

                TextButton {
                    type: TextButton.Tonal
                    text: Tr.tr("Snooze %1 min").arg(+Breaks.settings.snoozeMin)
                    onClicked: Breaks.snooze()
                }

                TextButton {
                    type: TextButton.Tonal
                    text: Tr.tr("Skip")
                    onClicked: Breaks.skip()
                }
            }
        }
    }
}
