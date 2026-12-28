pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The user's real name: the one typed in the dashboard settings, else the passwd
// GECOS field, else the login name. The dashboard badge and the break screen's away sign use it.
Singleton {
    id: root

    readonly property string user: Quickshell.env("USER")
    property string accountName
    readonly property string fullName: AiUsage.settings.fullName.trim() || accountName || user
    readonly property string firstName: fullName.split(" ")[0] || fullName

    Process {
        running: true
        command: ["getent", "passwd", root.user]
        stdout: StdioCollector {
            onStreamFinished: root.accountName = text.split(":")[4]?.split(",")[0].trim() ?? ""
        }
    }
}
