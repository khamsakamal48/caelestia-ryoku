pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Caelestia.Config
import Caelestia.I18n
import "../../components"
import "../../components/controls"
import "../../services"

// The break itself, on every screen: a full-screen cover over the desktop
// (near opaque for a movement break, so nothing on screen shows while you are
// away) with a countdown ring in Caelestia's look. Takes all input; the
// shortcuts underneath are held off by Breaks' submap once the break commits.
PanelWindow {
    id: win

    readonly property bool shown: Breaks.active
    readonly property bool eyes: Breaks.kind === "eyes"

    visible: shown || cover.opacity > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "ryoku-caelestia-break"

    Rectangle {
        id: cover

        anchors.fill: parent
        color: Qt.alpha(Colours.palette.m3surface, win.eyes ? 0.86 : Breaks.committed ? 1 : 0.97)
        opacity: win.shown ? 1 : 0
        focus: win.shown

        Keys.onEscapePressed: {
            if (!Breaks.committed)
                Breaks.skip();
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }

        // Swallow every click and wheel turn that misses the buttons.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: wheel => wheel.accepted = true
        }

        ColumnLayout {
            id: content

            anchors.centerIn: parent
            width: Math.min(560, parent.width - Tokens.padding.extraLarge * 2)
            spacing: Tokens.spacing.large

            scale: win.shown ? 1 : 0.92

            Behavior on scale {
                Anim {
                    type: Anim.DefaultSpatial
                }
            }

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: Tokens.spacing.medium
                implicitWidth: 240
                implicitHeight: 240

                CircularProgress {
                    anchors.fill: parent
                    value: 1 - Breaks.progress
                    strokeWidth: Tokens.padding.medium
                    wavy: true
                    wavePaused: !win.shown
                    fgColour: Breaks.committed ? Colours.palette.m3tertiary : Colours.palette.m3primary
                    bgColour: Colours.palette.m3surfaceContainerHighest

                    Behavior on value {
                        Anim {
                            duration: 1000
                            easing.type: Easing.Linear
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: win.eyes ? "visibility" : "directions_walk"
                        fill: 1
                        color: Breaks.committed ? Colours.palette.m3tertiary : Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Breaks.fmt(Breaks.remaining)
                        color: Colours.palette.m3onSurface
                        font: Tokens.font.clock.size(34).weight(Font.DemiBold).build()
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: win.eyes ? Tr.tr("Look away from the screen") : Tr.tr("Time for a walk")
                color: Colours.palette.m3onSurface
                font: Tokens.font.headline.medium
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: win.eyes ? Tr.tr("Rest your eyes on something far away until the timer runs out.") : Tr.tr("Stand up, stretch and move around. You can use your computer again in %1.").arg(Breaks.fmt(Breaks.remaining))
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.large
            }

            StyledRect {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: content.width
                visible: !win.eyes
                implicitWidth: hint.implicitWidth + Tokens.padding.large * 2
                implicitHeight: hint.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.full
                color: Breaks.committed ? Colours.palette.m3tertiaryContainer : Colours.palette.m3secondaryContainer

                RowLayout {
                    id: hint

                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, content.width - Tokens.padding.large * 2)
                    spacing: Tokens.spacing.small

                    MaterialIcon {
                        text: Breaks.committed ? "lock" : "timer"
                        color: Breaks.committed ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSecondaryContainer
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: Breaks.locking ? Tr.tr("Locking the screen…") : Breaks.committed ? Tr.tr("The screen locks when the break ends, so no one can use it while you're away") : Tr.tr("Skip or snooze in the next %1 s without locking").arg(Math.ceil(Breaks.graceLeft))
                        color: Breaks.committed ? Colours.palette.m3onTertiaryContainer : Colours.palette.m3onSecondaryContainer
                        font: Tokens.font.body.small
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Tokens.spacing.medium
                spacing: Tokens.spacing.medium

                TextButton {
                    visible: !Breaks.committed
                    type: TextButton.Tonal
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    font: Tokens.font.body.medium
                    text: Tr.tr("Snooze %1 min").arg(+Breaks.settings.snoozeMin)
                    onClicked: Breaks.snooze()
                }

                TextButton {
                    visible: !Breaks.committed
                    type: TextButton.Text
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    font: Tokens.font.body.medium
                    text: Tr.tr("Skip")
                    onClicked: Breaks.skip()
                }

                TextButton {
                    visible: Breaks.committed
                    disabled: Breaks.locking
                    type: TextButton.Filled
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    font: Tokens.font.body.medium
                    text: Tr.tr("I'm back")
                    onClicked: Breaks.imBack()
                }
            }
        }
    }
}
