import qs
import qs.services
import qs.modules.common
import QtQuick
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property int sidebarWidth: Appearance.sizes.sidebarWidth

    PanelWindow {
        id: panelWindow
        visible: GlobalStates.sidebarOpen

        function hide() {
            GlobalStates.sidebarOpen = false;
        }

        exclusiveZone: 0
        implicitWidth: sidebarWidth
        WlrLayershell.namespace: "quickshell:sidebar"
        WlrLayershell.keyboardFocus: GlobalStates.sidebarOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        readonly property bool anchorRight: {
            const pos = Config.options?.sidebar.position ?? "auto";
            if (pos === "left") return false;
            if (pos === "right") return true;
            if (Config.options?.bar.vertical) {
                return Config.options?.bar.bottom ?? false;
            }
            return true;
        }

        anchors {
            top: true
            left: !panelWindow.anchorRight
            right: panelWindow.anchorRight
            bottom: true
        }

        onVisibleChanged: {
            if (visible) {
                GlobalFocusGrab.addDismissable(panelWindow);
            } else {
                GlobalFocusGrab.removeDismissable(panelWindow);
            }
        }
        Connections {
            target: GlobalFocusGrab
            function onDismissed() {
                panelWindow.hide();
            }
        }

        Loader {
            id: sidebarContentLoader
            active: GlobalStates.sidebarOpen || Config?.options.sidebar.keepSidebarLoaded
            anchors {
                fill: parent
                margins: Appearance.sizes.hyprlandGapsOut
                leftMargin: panelWindow.anchorRight ? Appearance.sizes.elevationMargin : Appearance.sizes.hyprlandGapsOut
                rightMargin: panelWindow.anchorRight ? Appearance.sizes.hyprlandGapsOut : Appearance.sizes.elevationMargin
            }
            width: sidebarWidth - Appearance.sizes.hyprlandGapsOut - Appearance.sizes.elevationMargin
            height: parent.height - Appearance.sizes.hyprlandGapsOut * 2

            focus: GlobalStates.sidebarOpen
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    panelWindow.hide();
                }
            }

            sourceComponent: SidebarContent {}
        }
    }

    IpcHandler {
        target: "sidebar"

        function toggle(): void {
            GlobalStates.sidebarOpen = !GlobalStates.sidebarOpen;
        }

        function close(): void {
            GlobalStates.sidebarOpen = false;
        }

        function open(): void {
            GlobalStates.sidebarOpen = true;
        }
    }

    GlobalShortcut {
        name: "sidebarToggle"
        description: "Toggles sidebar on press"

        onPressed: {
            GlobalStates.sidebarOpen = !GlobalStates.sidebarOpen;
        }
    }
    GlobalShortcut {
        name: "sidebarOpen"
        description: "Opens sidebar on press"

        onPressed: {
            GlobalStates.sidebarOpen = true;
        }
    }
    GlobalShortcut {
        name: "sidebarClose"
        description: "Closes sidebar on press"

        onPressed: {
            GlobalStates.sidebarOpen = false;
        }
    }
}
