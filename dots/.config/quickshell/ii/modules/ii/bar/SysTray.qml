import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root
    implicitWidth: gridLayout.implicitWidth
    implicitHeight: gridLayout.implicitHeight
    property bool vertical: false
    property bool invertSide: false
    property bool trayOverflowOpen: false
    property bool showSeparator: true
    property bool showOverflowMenu: true
    property var activeMenu: null

    property list<var> pinnedItems: TrayService.pinnedItems
    property list<var> unpinnedItems: TrayService.unpinnedItems
    property int draggingPinnedIndex: -1
    property int targetPinnedIndex: -1
    property int draggingUnpinnedIndex: -1
    property int targetUnpinnedIndex: -1

    function updatePinnedTarget(draggedItem) {
        if (root.draggingPinnedIndex < 0) return;
        const dragCenter = root.vertical
            ? (draggedItem.y + draggedItem.dragContent.y + draggedItem.dragContent.height / 2)
            : (draggedItem.x + draggedItem.dragContent.x + draggedItem.dragContent.width / 2);
        let bestIdx = root.draggingPinnedIndex;
        let bestDist = Infinity;
        for (let i = 0; i < pinnedRepeater.count; i++) {
            const candidate = pinnedRepeater.itemAt(i);
            if (!candidate) continue;
            const candidatePos = root.vertical ? candidate.y : candidate.x;
            const candidateSize = root.vertical ? candidate.height : candidate.width;
            const dist = Math.abs(dragCenter - (candidatePos + candidateSize / 2));
            if (dist < bestDist) {
                bestDist = dist;
                bestIdx = i;
            }
        }
        root.targetPinnedIndex = bestIdx;
    }

    function updateUnpinnedTarget(draggedItem) {
        if (root.draggingUnpinnedIndex < 0) return;
        const dragCx = draggedItem.x + draggedItem.dragContent.x + draggedItem.dragContent.width / 2;
        const dragCy = draggedItem.y + draggedItem.dragContent.y + draggedItem.dragContent.height / 2;
        let bestIdx = root.draggingUnpinnedIndex;
        let bestDist = Infinity;
        for (let i = 0; i < unpinnedRepeater.count; i++) {
            const candidate = unpinnedRepeater.itemAt(i);
            if (!candidate) continue;
            const cx = candidate.x + candidate.width / 2;
            const cy = candidate.y + candidate.height / 2;
            const dist = (dragCx - cx) * (dragCx - cx) + (dragCy - cy) * (dragCy - cy);
            if (dist < bestDist) {
                bestDist = dist;
                bestIdx = i;
            }
        }
        root.targetUnpinnedIndex = bestIdx;
    }
    onUnpinnedItemsChanged: {
        if (unpinnedItems.length == 0) root.closeOverflowMenu();
    }

    function grabFocus() {
        focusGrab.active = true;
    }

    function setExtraWindowAndGrabFocus(window) {
        if (root.activeMenu && root.activeMenu !== window) {
            if (typeof root.activeMenu.close === "function")
                root.activeMenu.close();
            root.activeMenu = null;
        }
        root.activeMenu = window;
        root.grabFocus();
    }

    function releaseFocus() {
        focusGrab.active = false;
    }

    function closeOverflowMenu() {
        focusGrab.active = false;
    }

    onTrayOverflowOpenChanged: {
        if (root.trayOverflowOpen) {
            root.grabFocus();
        }
    }

    HyprlandFocusGrab {
        id: focusGrab
        active: false
        windows: [trayOverflowLayout.QsWindow?.window, root.activeMenu]
        onCleared: {
            root.trayOverflowOpen = false;
            if (root.activeMenu) {
                root.activeMenu.close();
                root.activeMenu = null;
            }
        }
    }

    GridLayout {
        id: gridLayout
        columns: root.vertical ? 1 : -1
        anchors.fill: parent
        rowSpacing: 8
        columnSpacing: 15

        RippleButton {
            id: trayOverflowButton
            visible: root.showOverflowMenu && root.unpinnedItems.length > 0
            toggled: root.trayOverflowOpen
            property bool containsMouse: hovered

            downAction: () => root.trayOverflowOpen = !root.trayOverflowOpen

            Layout.fillHeight: !root.vertical
            Layout.fillWidth: root.vertical
            Layout.preferredHeight: root.vertical ? 20 : -1
            background.implicitWidth: 24
            background.implicitHeight: 24
            background.anchors.centerIn: this
            colBackgroundToggled: Appearance.colors.colSecondaryContainer
            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
            colRippleToggled: Appearance.colors.colSecondaryContainerActive

            contentItem: MaterialSymbol {
                anchors.centerIn: parent
                iconSize: Appearance.font.pixelSize.larger
                text: "expand_more"
                horizontalAlignment: Text.AlignHCenter
                color: root.trayOverflowOpen ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer2
                rotation: (root.trayOverflowOpen ? 180 : 0) - (90 * root.vertical) + (180 * root.invertSide)
                Behavior on rotation {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }

            StyledPopup {
                id: overflowPopup
                hoverTarget: trayOverflowButton
                active: root.trayOverflowOpen && root.unpinnedItems.length > 0

                GridLayout {
                    id: trayOverflowLayout
                    anchors.centerIn: parent
                    columns: Math.ceil(Math.sqrt(root.unpinnedItems.length))
                    columnSpacing: 10
                    rowSpacing: 10

                    Repeater {
                        id: unpinnedRepeater
                        model: ScriptModel {
                            objectProp: "id"
                            values: root.unpinnedItems
                        }

                        delegate: SysTrayItem {
                            id: unpinnedItem
                            required property SystemTrayItem modelData
                            required property int index
                            item: modelData
                            dragAxis: Drag.XAndYAxis
                            opacity: dragging ? 0.85 : (root.draggingUnpinnedIndex !== -1 && index === root.targetUnpinnedIndex ? 0.55 : 1.0)
                            Layout.fillHeight: !root.vertical
                            Layout.fillWidth: root.vertical
                            onMenuClosed: root.releaseFocus();
                            onMenuOpened: (qsWindow) => root.setExtraWindowAndGrabFocus(qsWindow);
                            onDragStarted: {
                                root.draggingUnpinnedIndex = unpinnedItem.index;
                                root.targetUnpinnedIndex = unpinnedItem.index;
                            }
                            onDragMoved: root.updateUnpinnedTarget(unpinnedItem)
                            onDragFinished: (canceled) => {
                                const fromIdx = root.draggingUnpinnedIndex;
                                const toIdx = root.targetUnpinnedIndex;
                                root.draggingUnpinnedIndex = -1;
                                root.targetUnpinnedIndex = -1;
                                if (!canceled && fromIdx !== -1 && toIdx !== -1 && fromIdx !== toIdx) {
                                    Qt.callLater(() => TrayService.reorderUnpinned(fromIdx, toIdx));
                                }
                            }
                        }
                    }
                }
            }
        }

        Repeater {
            id: pinnedRepeater
            model: ScriptModel {
                objectProp: "id"
                values: root.pinnedItems
            }

            delegate: SysTrayItem {
                id: pinnedItem
                required property SystemTrayItem modelData
                required property int index
                item: modelData
                dragAxis: root.vertical ? Drag.YAxis : Drag.XAxis
                opacity: dragging ? 0.85 : (root.draggingPinnedIndex !== -1 && index === root.targetPinnedIndex ? 0.5 : 1.0)
                Layout.fillHeight: !root.vertical
                Layout.fillWidth: root.vertical
                onMenuClosed: root.releaseFocus();
                onMenuOpened: (qsWindow) => {
                    root.setExtraWindowAndGrabFocus(qsWindow);
                }
                onDragStarted: {
                    root.draggingPinnedIndex = pinnedItem.index;
                    root.targetPinnedIndex = pinnedItem.index;
                }
                onDragMoved: root.updatePinnedTarget(pinnedItem)
                onDragFinished: (canceled) => {
                    const fromIdx = root.draggingPinnedIndex;
                    const toIdx = root.targetPinnedIndex;
                    root.draggingPinnedIndex = -1;
                    root.targetPinnedIndex = -1;
                    if (!canceled && fromIdx !== -1 && toIdx !== -1 && fromIdx !== toIdx) {
                        Qt.callLater(() => TrayService.reorderPinned(fromIdx, toIdx));
                    }
                }
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
            font.pixelSize: Appearance.font.pixelSize.larger
            color: Appearance.colors.colSubtext
            text: "•"
            visible: root.showSeparator && SystemTray.items.values.length > 0
        }
    }
}
