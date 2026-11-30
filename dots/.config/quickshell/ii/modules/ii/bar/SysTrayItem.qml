pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

MouseArea {
    id: root
    required property SystemTrayItem item
    property bool targetMenuOpen: false
    property bool dragEnabled: true
    property int dragAxis: Drag.XAndYAxis
    readonly property bool dragging: drag.active
    readonly property alias dragContent: contentItem
    property bool wasDragged: false

    signal menuOpened(qsWindow: var)
    signal menuClosed()
    signal dragStarted()
    signal dragMoved()
    signal dragFinished(bool canceled)

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    implicitWidth: 20
    implicitHeight: 20
    z: root.dragging ? 100 : 0

    drag.target: root.dragEnabled ? contentItem : null
    drag.axis: root.dragAxis
    drag.threshold: 4

    onDraggingChanged: {
        if (root.dragging) {
            root.wasDragged = true;
            root.dragStarted();
        }
    }

    onPressed: (event) => {
        switch (event.button) {
        case Qt.LeftButton:
            root.wasDragged = false;
            break;
        case Qt.RightButton:
            if (item.hasMenu)
                if (menu.active && menu.item && typeof menu.item.close === "function")
                    menu.item.close();
                else 
                    menu.open();
            break;
        }
        event.accepted = true;
    }
    onPositionChanged: {
        if (root.drag.active) {
            root.dragMoved();
        }
    }
    onReleased: (event) => {
        if (event.button === Qt.LeftButton) {
            if (root.wasDragged) {
                contentItem.x = 0;
                contentItem.y = 0;
                root.dragFinished(false);
            } else {
                item.activate();
            }
            root.wasDragged = false;
        }
        event.accepted = true;
    }
    onCanceled: {
        if (root.wasDragged) {
            contentItem.x = 0;
            contentItem.y = 0;
            root.dragFinished(true);
            root.wasDragged = false;
        }
    }
    onEntered: {
        tooltip.text = TrayService.getTooltipForItem(root.item);
    }

    Loader {
        id: menu
        function open() {
            menu.active = true;
        }
        active: false
        sourceComponent: SysTrayMenu {
            Component.onCompleted: this.open();
            trayItemMenuHandle: root.item.menu
            trayItemId: root.item.id
            anchor {
                window: root.QsWindow.window
                item: root
                gravity: Config.options.bar.vertical
                    ? (Config.options.bar.bottom ? Edges.Left : Edges.Right)
                    : (Config.options.bar.bottom ? Edges.Top : Edges.Bottom)
                edges: Config.options.bar.vertical
                    ? (Config.options.bar.bottom ? Edges.Left : Edges.Right)
                    : (Config.options.bar.bottom ? Edges.Top : Edges.Bottom)
            }
            onMenuOpened: (window) => root.menuOpened(window);
            onMenuClosed: {
                root.menuClosed();
                menu.active = false;
            }
        }
    }

    Item {
        id: contentItem
        width: root.width
        height: root.height
        opacity: root.dragging ? 0.75 : 1.0

        IconImage {
            id: trayIcon
            visible: !Config.options.tray.monochromeIcons
            source: root.item.icon
            anchors.centerIn: parent
            width: parent.width
            height: parent.height
        }

        Loader {
            active: Config.options.tray.monochromeIcons
            anchors.fill: trayIcon
            sourceComponent: Item {
                Desaturate {
                    id: desaturatedIcon
                    visible: false // There's already color overlay
                    anchors.fill: parent
                    source: trayIcon
                    desaturation: 0.8 // 1.0 means fully grayscale
                }
                ColorOverlay {
                    anchors.fill: desaturatedIcon
                    source: desaturatedIcon
                    color: ColorUtils.transparentize(Appearance.colors.colOnLayer0, 0.9)
                }
            }
        }
    }

    PopupToolTip {
        id: tooltip
        extraVisibleCondition: root.containsMouse && !root.dragging
        alternativeVisibleCondition: extraVisibleCondition
        anchorEdges: (!Config.options.bar.bottom && !Config.options.bar.vertical) ? Edges.Bottom : Edges.Top
    }

}
