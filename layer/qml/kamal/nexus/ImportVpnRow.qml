import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Caelestia.Config
import Caelestia.I18n
import "../../components/filedialog"
import "../../services"
import "../../utils"
import "../../modules/nexus/common"

// Add VPN provider page: import an .ovpn file into openvpn3 and add it as a provider.
ColumnLayout {
    id: root

    property string file
    property string error

    signal imported

    Layout.fillWidth: true
    spacing: Tokens.spacing.extraSmall / 2

    FileDialog {
        id: picker

        title: Tr.tr("Select an OpenVPN file")
        filterLabel: Tr.tr("OpenVPN profiles")
        filters: ["ovpn", "conf"]
        onAccepted: path => {
            root.file = path;
            root.error = "";
            importer.exec(["python3", "-I", Paths.toLocalFile(Qt.resolvedUrl("../scripts/ovpn-import.py")), path]);
        }
    }

    Process {
        id: importer

        stdout: StdioCollector {
            id: out
        }
        stderr: StdioCollector {
            id: err
        }
        onExited: exitCode => {
            const profile = out.text.trim();
            if (exitCode !== 0 || !profile) {
                root.error = err.text.trim().split("\n").pop() || Tr.tr("The import failed");
                return;
            }
            VPN.addProvider({
                name: "openvpn3",
                displayName: root.file.split("/").pop().replace(/\.[^.]+$/, ""),
                interface: profile,
                connectCmd: [],
                disconnectCmd: []
            });
            root.imported();
        }
    }

    RowButton {
        first: true
        last: true
        icon: "upload_file"
        text: Tr.tr("Import .ovpn file")
        subtext: importer.running ? Tr.tr("Importing...") : root.error ? Tr.tr("Not imported: %1").arg(root.error) : Tr.tr("Adds an OpenVPN profile; no other fields needed")
        subLabel.wrapMode: Text.Wrap
        disabled: importer.running
        onClicked: picker.open()
    }
}
