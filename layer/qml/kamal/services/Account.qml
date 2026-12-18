pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The account's real name, from the passwd GECOS field (the login name when it
// is empty): the dashboard badge and the break screen's away sign use it.
Singleton {
    id: root

    readonly property string user: Quickshell.env("USER")
    property string fullName: user
    readonly property string firstName: fullName.split(" ")[0] || fullName

    Process {
        running: true
        command: ["getent", "passwd", root.user]
        stdout: StdioCollector {
            onStreamFinished: root.fullName = text.split(":")[4]?.split(",")[0].trim() || root.user
        }
    }
}
