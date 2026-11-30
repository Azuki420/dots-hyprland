pragma Singleton

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

Singleton {
    id: root

    property bool smartTray: Config.options.tray.filterPassive
    property list<var> itemsInUserList: sortByOrder(SystemTray.items.values.filter(i => (Config.options.tray.pinnedItems.includes(i.id) && (!smartTray || i.status !== Status.Passive))))
    property list<var> itemsNotInUserList: sortByOrder(SystemTray.items.values.filter(i => (!Config.options.tray.pinnedItems.includes(i.id) && (!smartTray || i.status !== Status.Passive))))

    property bool invertPins: Config.options.tray.invertPinnedItems
    property list<var> pinnedItems: invertPins ? itemsNotInUserList : itemsInUserList
    property list<var> unpinnedItems: invertPins ? itemsInUserList : itemsNotInUserList

    function sortByOrder(items) {
        const order = Config.options.tray.itemOrder ?? [];
        if (order.length === 0) return items;
        return [...items].sort((a, b) => {
            const idxA = order.indexOf(a.id);
            const idxB = order.indexOf(b.id);
            if (idxA === -1 && idxB === -1) return 0;
            if (idxA === -1) return 1;
            if (idxB === -1) return -1;
            return idxA - idxB;
        });
    }

    function reorderInList(items, fromIndex, toIndex) {
        if (fromIndex === toIndex || fromIndex < 0 || toIndex < 0
                || fromIndex >= items.length || toIndex >= items.length) {
            return;
        }
        const reorderedIds = items.map(i => i.id);
        const [moved] = reorderedIds.splice(fromIndex, 1);
        reorderedIds.splice(toIndex, 0, moved);

        const idSet = new Set(reorderedIds);
        const existingOrder = [...(Config.options.tray.itemOrder ?? [])];
        const newOrder = [];
        let nextIdx = 0;

        for (let i = 0; i < existingOrder.length; i++) {
            if (idSet.has(existingOrder[i])) {
                if (nextIdx < reorderedIds.length) {
                    newOrder.push(reorderedIds[nextIdx++]);
                }
            } else {
                newOrder.push(existingOrder[i]);
            }
        }
        while (nextIdx < reorderedIds.length) {
            newOrder.push(reorderedIds[nextIdx++]);
        }

        Config.options.tray.itemOrder = newOrder;
    }

    function reorderPinned(fromIndex, toIndex) {
        reorderInList(root.pinnedItems, fromIndex, toIndex);
    }

    function reorderUnpinned(fromIndex, toIndex) {
        reorderInList(root.unpinnedItems, fromIndex, toIndex);
    }

    function getTooltipForItem(item) {
        var result = item.tooltipTitle.length > 0 ? item.tooltipTitle
                : (item.title.length > 0 ? item.title : item.id);
        if (item.tooltipDescription.length > 0) result += " • " + item.tooltipDescription;
        if (Config.options.tray.showItemId) result += "\n[" + item.id + "]";
        return result;
    }

    // Pinning
    function pin(itemId) {
        var pins = Config.options.tray.pinnedItems;
        if (pins.includes(itemId)) return;
        Config.options.tray.pinnedItems.push(itemId);
    }
    function unpin(itemId) {
        Config.options.tray.pinnedItems = Config.options.tray.pinnedItems.filter(id => id !== itemId);
    }
    function isPinned(itemId) {
        for (var i = 0; i < root.pinnedItems.length; i++) {
            if (root.pinnedItems[i].id === itemId)
                return true;
        }
        return false;
    }

    function togglePin(itemId) {
        var pins = Config.options.tray.pinnedItems;
        if (pins.includes(itemId)) {
            unpin(itemId)
        } else {
            pin(itemId)
        }
    }

}
