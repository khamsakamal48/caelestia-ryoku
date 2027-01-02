pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import shell.services as R
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Scheme
import "../../components"
import "../../components/controls"
import "../../port/multimedia"
import "../../services"
import "../services"

// The break itself, on every screen: a full-screen cover over the desktop
// (the wallpaper, blurred and dimmed, so it is never a white flash in light
// mode and nothing on screen shows while you are away) with a countdown ring in Caelestia's look. Takes all input; the
// shortcuts underneath are held off by Breaks' submap once the break commits.
// Committed, it is an away sign for whoever passes ("Kamal is on a break,
// back in about 4 min") and any key or click locks the session.
PanelWindow {
    id: win

    readonly property bool shown: Breaks.active
    readonly property bool eyes: Breaks.kind === "eyes"
    readonly property bool away: Breaks.committed
    readonly property string firstName: Account.firstName
    // Light-on-dark in both themes: the cover is always a dimmed wallpaper.
    readonly property color fg: "#F4F4F6"
    readonly property color fgBody: Qt.alpha(fg, 0.78)
    readonly property color fgCaption: Qt.alpha(fg, 0.6)
    readonly property color accent: Breaks.committed ? Colours.palette.tertiaryFixedDim : Colours.palette.primaryFixedDim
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
        color: "#101014" // under the wallpaper, in case it is missing
        opacity: win.shown ? 1 : 0
        focus: win.shown

        Item {
            anchors.fill: parent

            layer.enabled: true
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1
                blurMax: 64
                blurMultiplier: 1
            }

            // A still frame (Visual pauses a video wallpaper), as the lock screen draws it.
            Loader {
                anchors.fill: parent
                active: win.visible

                sourceComponent: Visual {
                    source: R.Session.wallpaper
                    playing: false
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: win.eyes ? 0.45 : 0.55
        }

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
                    fgColour: win.accent
                    bgColour: Qt.alpha("white", 0.18)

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
                        color: win.accent
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Breaks.fmt(Breaks.remaining)
                        color: win.fg
                        font: Tokens.font.clock.size(34).weight(Font.DemiBold).build()
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: win.eyes ? Tr.tr("Look away from the screen") : win.away ? (win.firstName ? Tr.tr("%1 is on a break").arg(win.firstName) : Tr.tr("On a break")) : Tr.tr("Time for a walk")
                color: win.fg
                font: Tokens.font.headline.medium
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: win.eyes ? Tr.tr("Rest your eyes on something far away until the timer runs out.") : win.away ? (Breaks.remaining < 60 ? Tr.tr("Back in less than a minute") : Tr.tr("Back in about %1 min · around %2").arg(Math.ceil(Breaks.remaining / 60)).arg(win.backAt)) : Tr.tr("Stand up, stretch and move around. You can use your computer again in %1.").arg(Breaks.fmt(Breaks.remaining))
                color: win.fgBody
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
                    color: win.fgCaption
                }

                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: Tr.tr("You can snooze or skip for the next %1 s. After that the screen locks when the break ends").arg(Math.ceil(Breaks.graceLeft))
                    color: win.fgCaption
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
            color: win.fgCaption
            font: Tokens.font.body.small
        }
    }
}
