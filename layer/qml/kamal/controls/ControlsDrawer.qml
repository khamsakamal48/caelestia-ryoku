pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Ryoku.Ui.Singletons as RUi
import "../../config"
import "../../components"
import "../services"

// Ryoku's Controls (Super+Escape, ~/.config/hypr/user.lua), its content
// untouched, hosted as a Caelestia drawer: centred on the right border and
// melting out of it like the session menu. It opens on the `caelestia#controls`
// route, never through Ryoku's SidebarState, so Ryoku's own Controls window
// stays closed and no Ryoku file is forked. Escape, a click outside (the
// frame's focus grab) or opening the notification sidebar closes it.
Item {
    id: root

    required property ShellScreen screen
    required property ScreenState screenState

    readonly property bool shouldBeActive: screenState.controls
    // Ryoku's Controls card width (modules/sidebar/QsLook.qml `width`) at this screen's UI scale.
    // (read through a property: the item test takes `Tokens.x` for Caelestia's own tokens)
    readonly property var ryokuUi: RUi.Tokens
    readonly property real s: ryokuUi.uiScaleFor(screen ? screen.name : "")
    property real offsetScale: shouldBeActive ? 0 : 1

    onShouldBeActiveChanged: if (shouldBeActive) KeepAwake.refresh()

    visible: offsetScale < 1
    anchors.rightMargin: (-implicitWidth - 5) * offsetScale
    implicitWidth: Math.min(440 * s, (parent?.width ?? 1000) - 40)
    implicitHeight: Math.min(parent?.height ?? 800, content.item?.fittedHeight ?? 320 * s)
    opacity: 1 - offsetScale

    Behavior on offsetScale {
        Anim {}
    }

    // Another drawer opening by its own shortcut (Super+G, the session menu...)
    // closes this one, so two drawers never share the right border.
    Connections {
        target: root.screenState

        function closeIf(open: bool): void {
            if (open)
                root.screenState.controls = false;
        }
        function onSidebarChanged(): void {
            closeIf(root.screenState.sidebar);
        }
        function onSessionChanged(): void {
            closeIf(root.screenState.session);
        }
        function onLauncherChanged(): void {
            closeIf(root.screenState.launcher);
        }
        function onDashboardChanged(): void {
            closeIf(root.screenState.dashboard);
        }
    }

    Loader {
        id: content

        anchors.fill: parent
        active: root.shouldBeActive || root.visible
        focus: root.shouldBeActive
        Keys.onEscapePressed: {
            if (!(item?.back?.() ?? false))
                root.screenState.controls = false;
        }
        Component.onCompleted: setSource(Quickshell.shellPath("modules/sidebar/SidebarChrome.qml"), {
            screen: root.screen,
            s: Qt.binding(() => root.s),
            active: Qt.binding(() => root.shouldBeActive)
        })

        Connections {
            target: content.item
            ignoreUnknownSignals: true

            function onCloseRequested(): void {
                root.screenState.controls = false;
            }
        }
    }
}
