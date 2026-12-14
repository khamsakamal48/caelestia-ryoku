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
import "../../utils"

// The break itself, on every screen: a full-screen cover over the desktop
// (near opaque for a movement break, so nothing on screen shows while you are
// away) with a countdown ring in Caelestia's look. Takes all input; the
// shortcuts underneath are held off by Breaks' submap once the break commits.
// Committed, it is an away sign for whoever passes ("Kamal is on a break,
// back in about 4 min") and any key or click locks the session.
PanelWindow {
    id: win

    readonly property bool shown: Breaks.active
    readonly property bool eyes: Breaks.kind === "eyes"
    readonly property bool away: Breaks.committed
    readonly property string firstName: SysInfo.fullName.split(" ")[0] || SysInfo.fullName
    readonly property string backAt: Qt.formatTime(new Date(Breaks.breakStart + Breaks.breakLen * 1000), Units.twelveHourClock ? "h:mm AP" : "hh:mm")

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

        // Committed, any key locks (you, back at the desk, or someone else);
        // before that, Escape skips.
        Keys.onPressed: event => {
            if (Breaks.committed)
                Breaks.imBack();
            else if (event.key === Qt.Key_Escape)
                Breaks.skip();
            event.accepted = true;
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
            onPressed: if (Breaks.committed) Breaks.imBack()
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
                text: win.eyes ? Tr.tr("Look away from the screen") : win.away ? (win.firstName ? Tr.tr("%1 is on a break").arg(win.firstName) : Tr.tr("On a break")) : Tr.tr("Time for a walk")
                color: Colours.palette.m3onSurface
                font: Tokens.font.headline.medium
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: win.eyes ? Tr.tr("Rest your eyes on something far away until the timer runs out.") : win.away ? (Breaks.remaining < 60 ? Tr.tr("Back in less than a minute") : Tr.tr("Back in about %1 min · around %2").arg(Math.ceil(Breaks.remaining / 60)).arg(win.backAt)) : Tr.tr("Stand up, stretch and move around. You can use your computer again in %1.").arg(Breaks.fmt(Breaks.remaining))
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.large
            }

            RowLayout {
                visible: !win.away
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Tokens.spacing.medium
                spacing: Tokens.spacing.medium

                TextButton {
                    visible: !Breaks.committed
                    type: TextButton.Filled
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    font: Tokens.font.body.medium
                    text: Tr.tr("Snooze %1 min").arg(+Breaks.settings.snoozeMin)
                    onClicked: Breaks.snooze()
                }

                TextButton {
                    visible: !Breaks.committed
                    type: TextButton.Tonal
                    horizontalPadding: Tokens.padding.extraLarge
                    verticalPadding: Tokens.padding.medium
                    font: Tokens.font.body.medium
                    text: Tr.tr("Skip")
                    onClicked: Breaks.skip()
                }
            }

            // Plain caption, not a container: in Caelestia a filled shape reads as a button.
            RowLayout {
                visible: !win.eyes && !win.away
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: content.width
                spacing: Tokens.spacing.small

                MaterialIcon {
                    text: "timer"
                    color: Colours.palette.m3outline
                }

                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: Tr.tr("You can snooze or skip for the next %1 s. After that the screen locks when the break ends").arg(Math.ceil(Breaks.graceLeft))
                    color: Colours.palette.m3outline
                    font: Tokens.font.body.small
                }
            }
        }

        // For you, back at the desk: the lock asks for your password.
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Tokens.padding.extraLarge * 2
            visible: win.away
            text: Breaks.locking ? Tr.tr("Locking…") : Tr.tr("Press any key to sign in")
            color: Colours.palette.m3outline
            font: Tokens.font.body.small
        }
    }
}
