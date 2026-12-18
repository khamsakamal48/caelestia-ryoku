import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import "../../components"
import "../../services"
import "../services"
import "../../modules/nexus/common"

// Nexus > Breaks: the break reminders' settings (cae-extras/services/Breaks.qml,
// stored in ~/.config/caelestia/breaks.json).
PageBase {
    id: root

    title: Tr.tr("Breaks")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader {
            first: true
            text: Tr.tr("Now")
        }

        InfoRow {
            first: true
            icon: "directions_walk"
            label: Tr.tr("Next movement break")
            value: !Breaks.settings.moveEnabled ? Tr.tr("Off") : Breaks.postponeReason ? Tr.tr("Waiting (%1)").arg(Breaks.postponeReason === "call" ? Tr.tr("call") : Tr.tr("fullscreen")) : Tr.tr("in %1").arg(Breaks.fmtIn(Breaks.nextMoveIn))
        }

        InfoRow {
            icon: "visibility"
            label: Tr.tr("Next eye break")
            value: Breaks.settings.eyesEnabled ? Tr.tr("in %1").arg(Breaks.fmtIn(Breaks.nextEyesIn)) : Tr.tr("Off")
        }

        RowButton {
            last: true
            icon: "self_improvement"
            text: Tr.tr("Take a break now")
            subtext: Tr.tr("Start a movement break (Super+Shift+B)")
            onClicked: Breaks.startNow("movement")
        }

        SectionHeader {
            text: Tr.tr("Movement breaks")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Movement breaks")
            subtext: Tr.tr("Stand up and walk away from the desk")
            checked: Breaks.settings.moveEnabled
            onToggled: Breaks.settings.moveEnabled = checked
        }

        StepperRow {
            label: Tr.tr("Every")
            subtext: Tr.tr("Minutes of screen time between breaks")
            value: Breaks.settings.moveEvery
            from: 15
            to: 180
            stepSize: 5
            onMoved: v => Breaks.settings.moveEvery = v
        }

        StepperRow {
            label: Tr.tr("Break length")
            subtext: Tr.tr("Minutes away from the screen")
            value: Breaks.settings.moveFor
            from: 1
            to: 30
            stepSize: 1
            onMoved: v => Breaks.settings.moveFor = v
        }

        StepperRow {
            last: true
            label: Tr.tr("Grace period")
            subtext: Tr.tr("Seconds to skip or snooze an unannounced break before it locks the screen when it ends. None after a heads-up or a break you start")
            value: Breaks.settings.graceSec
            from: 5
            to: 120
            stepSize: 5
            onMoved: v => Breaks.settings.graceSec = v
        }

        SectionHeader {
            text: Tr.tr("Eye breaks")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Eye breaks")
            subtext: Tr.tr("Look at something far away. Never locks the screen")
            checked: Breaks.settings.eyesEnabled
            onToggled: Breaks.settings.eyesEnabled = checked
        }

        StepperRow {
            label: Tr.tr("Every")
            subtext: Tr.tr("Minutes of screen time between eye breaks")
            value: Breaks.settings.eyesEvery
            from: 5
            to: 60
            stepSize: 5
            onMoved: v => Breaks.settings.eyesEvery = v
        }

        StepperRow {
            last: true
            label: Tr.tr("Break length")
            subtext: Tr.tr("Seconds to look away")
            value: Breaks.settings.eyesFor
            from: 10
            to: 120
            stepSize: 5
            onMoved: v => Breaks.settings.eyesFor = v
        }

        SectionHeader {
            text: Tr.tr("Behaviour")
        }

        ToggleRow {
            first: true
            text: Tr.tr("Heads-up")
            subtext: Tr.tr("A card one minute before a movement break")
            checked: Breaks.settings.headsUp
            onToggled: Breaks.settings.headsUp = checked
        }

        ToggleRow {
            text: Tr.tr("Chime when a break ends")
            subtext: Tr.tr("A soft bell when the timer runs out, so you can keep your eyes closed")
            checked: Breaks.settings.chime
            onToggled: Breaks.settings.chime = checked
        }

        StepperRow {
            label: Tr.tr("Snooze")
            subtext: Tr.tr("Minutes a snooze puts a break off")
            value: Breaks.settings.snoozeMin
            from: 1
            to: 30
            stepSize: 1
            onMoved: v => Breaks.settings.snoozeMin = v
        }

        ToggleRow {
            text: Tr.tr("Wait during calls")
            subtext: Tr.tr("Hold breaks while the microphone or camera is in use")
            checked: Breaks.settings.postponeInCalls
            onToggled: Breaks.settings.postponeInCalls = checked
        }

        ToggleRow {
            last: true
            text: Tr.tr("Wait during fullscreen apps")
            subtext: Tr.tr("Hold breaks while a fullscreen window, such as a game or slides, is focused")
            checked: Breaks.settings.postponeFullscreen
            onToggled: Breaks.settings.postponeFullscreen = checked
        }
    }
}
