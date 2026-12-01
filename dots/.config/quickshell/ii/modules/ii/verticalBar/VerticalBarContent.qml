import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.bar as Bar
import qs.modules.ii.bar.weather

Item { // Bar content region
    id: root

    property var screen: root.QsWindow.window?.screen
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)

    function sectionNaturalHeight(repeater, spacing) {
        let total = 0;
        let visibleCount = 0;
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            if (!item || !item.visible) continue;
            if (visibleCount > 0) total += spacing;
            total += item.implicitHeight;
            visibleCount++;
        }
        return total;
    }

    readonly property real autoCenterOffset: {
        const total = root.height;
        const c = middleSection.height;
        const s = sectionNaturalHeight(topSectionRepeater, topSectionColumnLayout.spacing);
        const e = sectionNaturalHeight(bottomSectionRepeater, bottomSectionColumnLayout.spacing);
        const gap = (Config.options?.bar.borderless ?? false) ? 0 : 4;
        if (total <= 0) return 0;
        const minOff = s + gap - (total - c) / 2;
        const maxOff = (total - c) / 2 - e - gap;
        if (minOff > maxOff) return Math.round((minOff + maxOff) / 2);
        return Math.round(Math.max(minOff, Math.min(maxOff, 0)));
    }
    readonly property real effectiveCenterOffset: autoCenterOffset + (Config.options?.bar.centerOffset ?? 0)

    component HorizontalBarSeparator: Rectangle {
        Layout.leftMargin: Appearance.sizes.baseBarHeight / 3
        Layout.rightMargin: Appearance.sizes.baseBarHeight / 3
        Layout.fillWidth: true
        implicitHeight: 1
        color: Appearance.colors.colOutlineVariant
    }

    function isElementVisible(elementId) {
        if ((Config.options?.bar.layout.disabled ?? []).includes(elementId)) return false;
        if (elementId === "battery") return Battery.available;
        if (elementId === "weather") return Config.options.bar.weather.enable;
        return elementId === "appDrawer"
            || elementId === "resources"
            || elementId === "media"
            || elementId === "workspaces"
            || elementId === "clock"
            || elementId === "weather"
            || elementId === "tray"
            || elementId === "indicators";
    }

    function hasPreviousVisible(list, index) {
        if (!list) return false;
        for (let i = 0; i < index; i++) {
            if (isElementVisible(list[i])) return true;
        }
        return false;
    }

    function isLastVisible(list, index) {
        if (!list) return true;
        for (let i = index + 1; i < list.length; i++) {
            if (isElementVisible(list[i])) return false;
        }
        return true;
    }

    component VerticalElementSlot: Item {
        id: slot
        required property string elementId
        required property string section
        required property int elementIndex
        required property var sectionList

        readonly property bool elementVisible: root.isElementVisible(elementId)
        readonly property bool isFirst: !root.hasPreviousVisible(sectionList, elementIndex)
        readonly property bool isLast: root.isLastVisible(sectionList, elementIndex)
        readonly property bool showSeparator: section === "center" && (Config.options?.bar.borderless ?? false) && (Config.options?.bar.showGroupSeparators ?? true) && !isFirst
        readonly property real topPad: {
            if (elementId === "appDrawer" && section === "start" && isFirst)
                return (Appearance.sizes.baseVerticalBarWidth - 40) / 2 + Appearance.sizes.hyprlandGapsOut;
            if (elementId === "indicators" && section === "start" && isFirst)
                return Appearance.rounding.screenRounding;
            return 0;
        }
        readonly property real bottomPad: {
            if (elementId === "appDrawer" && section === "end" && isLast)
                return (Appearance.sizes.baseVerticalBarWidth - 40) / 2 + Appearance.sizes.hyprlandGapsOut;
            if (elementId === "indicators" && section === "end" && isLast)
                return Appearance.rounding.screenRounding;
            return 0;
        }

        visible: elementVisible
        implicitWidth: Appearance.sizes.baseVerticalBarWidth
        implicitHeight: elementVisible ? ((showSeparator ? separator.implicitHeight + 4 : 0) + (loader.item ? loader.item.implicitHeight : 0) + topPad + bottomPad) : 0

        Rectangle {
            id: separator
            visible: slot.showSeparator
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: Appearance.sizes.baseBarHeight / 3
                rightMargin: Appearance.sizes.baseBarHeight / 3
            }
            height: 1
            implicitHeight: 1
            color: Appearance.colors.colOutlineVariant
        }

        Loader {
            id: loader
            active: slot.elementVisible
            anchors {
                top: separator.visible ? separator.bottom : parent.top
                topMargin: (separator.visible ? 4 : 0) + slot.topPad
                horizontalCenter: parent.horizontalCenter
            }
            sourceComponent: {
                switch (slot.elementId) {
                    case "appDrawer": return appDrawerComp;
                    case "resources": return resourcesComp;
                    case "media": return mediaComp;
                    case "workspaces": return workspacesComp;
                    case "clock": return clockComp;
                    case "battery": return batteryComp;
                    case "weather": return weatherComp;
                    case "tray": return trayComp;
                    case "indicators": return indicatorsComp;
                    default: return null;
                }
            }
        }
    }

    Component {
        id: appDrawerComp
        Bar.LeftSidebarButton {
            colBackground: ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
        }
    }

    Component {
        id: resourcesComp
        Bar.BarGroup {
            vertical: true
            padding: 8
            Resources {
                Layout.fillWidth: true
                Layout.fillHeight: false
            }
        }
    }

    Component {
        id: mediaComp
        Bar.BarGroup {
            vertical: true
            padding: 8
            VerticalMedia {
                Layout.fillWidth: true
                Layout.fillHeight: false
            }
        }
    }

    Component {
        id: workspacesComp
        Bar.BarGroup {
            vertical: true
            padding: 6
            Bar.Workspaces {
                id: workspacesWidget
                vertical: true
                MouseArea {
                    // Right-click to toggle overview
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton

                    onPressed: event => {
                        if (event.button === Qt.RightButton) {
                            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
                        }
                    }
                }
            }
        }
    }

    Component {
        id: clockComp
        Bar.BarGroup {
            vertical: true
            padding: 8
            VerticalClockWidget {
                Layout.fillWidth: true
                Layout.fillHeight: false
            }
        }
    }

    Component {
        id: batteryComp
        Bar.BarGroup {
            vertical: true
            padding: 8
            BatteryIndicator {
                Layout.fillWidth: true
                Layout.fillHeight: false
            }
        }
    }

    Component {
        id: weatherComp
        Bar.BarGroup {
            vertical: true
            padding: 6
            WeatherBar {
                vertical: true
                Layout.fillWidth: true
            }
        }
    }

    Component {
        id: trayComp
        Bar.SysTray {
            vertical: true
            width: Appearance.sizes.baseVerticalBarWidth
            invertSide: Config?.options.bar.bottom
        }
    }

    Component {
        id: indicatorsComp
        RippleButton { // Sidebar button
            id: sidebarButton

            implicitHeight: indicatorsColumnLayout.implicitHeight + 4 * 2
            implicitWidth: indicatorsColumnLayout.implicitWidth + 6 * 2

            buttonRadius: Appearance.rounding.full
            colBackground: ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            colBackgroundToggled: Appearance.colors.colSecondaryContainer
            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
            colRippleToggled: Appearance.colors.colSecondaryContainerActive
            toggled: GlobalStates.sidebarOpen
            property color colText: toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0

            Behavior on colText {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }

            onPressed: {
                GlobalStates.sidebarOpen = !GlobalStates.sidebarOpen;
            }

            ColumnLayout {
                id: indicatorsColumnLayout
                anchors.centerIn: parent
                property real realSpacing: 6
                spacing: 0

                Revealer {
                    vertical: true
                    reveal: Audio.sink?.audio?.muted ?? false
                    Layout.fillWidth: true
                    Layout.bottomMargin: reveal ? indicatorsColumnLayout.realSpacing : 0
                    Behavior on Layout.bottomMargin {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    MaterialSymbol {
                        text: "volume_off"
                        iconSize: Appearance.font.pixelSize.larger
                        color: sidebarButton.colText
                    }
                }
                Revealer {
                    vertical: true
                    reveal: Audio.source?.audio?.muted ?? false
                    Layout.fillWidth: true
                    Layout.bottomMargin: reveal ? indicatorsColumnLayout.realSpacing : 0
                    Behavior on Layout.topMargin {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    MaterialSymbol {
                        text: "mic_off"
                        iconSize: Appearance.font.pixelSize.larger
                        color: sidebarButton.colText
                    }
                }
                Bar.HyprlandXkbIndicator {
                    vertical: true
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: indicatorsColumnLayout.realSpacing
                    color: sidebarButton.colText
                }
                Revealer {
                    vertical: true
                    reveal: Notifications.silent || Notifications.unread > 0
                    Layout.fillWidth: true
                    Layout.bottomMargin: reveal ? indicatorsColumnLayout.realSpacing : 0
                    implicitHeight: reveal ? notificationUnreadCount.implicitHeight : 0
                    implicitWidth: reveal ? notificationUnreadCount.implicitWidth : 0
                    Behavior on Layout.bottomMargin {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    Bar.NotificationUnreadCount {
                        id: notificationUnreadCount
                    }
                }
                MaterialSymbol {
                    text: Network.materialSymbol
                    iconSize: Appearance.font.pixelSize.larger
                    color: sidebarButton.colText
                }
                MaterialSymbol {
                    Layout.topMargin: indicatorsColumnLayout.realSpacing
                    visible: BluetoothStatus.available
                    text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                    iconSize: Appearance.font.pixelSize.larger
                    color: sidebarButton.colText
                }
            }
        }
    }

    // Background shadow
    Loader {
        active: Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1
        anchors.fill: barBackground
        sourceComponent: StyledRectangularShadow {
            anchors.fill: undefined // The loader's anchors act on this, and this should not have any anchor
            target: barBackground
        }
    }
    // Background
    Rectangle {
        id: barBackground
        anchors {
            fill: parent
            margins: Config.options.bar.cornerStyle === 1 ? (Appearance.sizes.hyprlandGapsOut) : 0 // idk why but +1 is needed
        }
        color: Config.options.bar.showBackground ? Appearance.colors.colLayer0 : "transparent"
        radius: Config.options.bar.cornerStyle === 1 ? Appearance.rounding.windowRounding : 0
        border.width: Config.options.bar.cornerStyle === 1 ? 1 : 0
        border.color: Appearance.colors.colLayer0Border
    }

    FocusedScrollMouseArea { // Top section | scroll to change brightness
        id: barTopSectionMouseArea
        anchors.top: parent.top
        implicitHeight: topSectionColumnLayout.implicitHeight
        implicitWidth: Appearance.sizes.baseVerticalBarWidth
        height: Math.max(0, (root.height - middleSection.height) / 2 + root.effectiveCenterOffset)
        width: Appearance.sizes.verticalBarWidth

        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onPressed: event => {
            if (event.button === Qt.LeftButton)
                GlobalStates.appDrawerOpen = !GlobalStates.appDrawerOpen;
        }

        ColumnLayout { // Content
            id: topSectionColumnLayout
            anchors.fill: parent
            spacing: 4

            Repeater {
                id: topSectionRepeater
                model: Config.options.bar.layout.start
                delegate: VerticalElementSlot {
                    required property string modelData
                    required property int index
                    elementId: modelData
                    section: "start"
                    elementIndex: index
                    sectionList: Config.options.bar.layout.start
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            Item {
                Layout.fillHeight: true
            }
            
        }
    }

    Column { // Middle section
        id: middleSection
        anchors {
            horizontalCenter: parent.horizontalCenter
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: root.effectiveCenterOffset
        }
        spacing: 4

        Repeater {
            model: Config.options.bar.layout.center
            delegate: VerticalElementSlot {
                required property string modelData
                required property int index
                elementId: modelData
                section: "center"
                elementIndex: index
                sectionList: Config.options.bar.layout.center
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }

    FocusedScrollMouseArea { // Bottom section | scroll to change volume
        id: barBottomSectionMouseArea

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        implicitWidth: Appearance.sizes.baseVerticalBarWidth
        implicitHeight: bottomSectionColumnLayout.implicitHeight
        
        onScrollDown: Audio.decrementVolume();
        onScrollUp: Audio.incrementVolume();
        onMovedAway: GlobalStates.osdVolumeOpen = false;
        onPressed: event => {
            if (event.button === Qt.LeftButton) {
                GlobalStates.sidebarOpen = !GlobalStates.sidebarOpen;
            }
        }

        ColumnLayout {
            id: bottomSectionColumnLayout
            anchors.fill: parent
            spacing: 4

            Item { 
                Layout.fillWidth: true
                Layout.fillHeight: true 
            }

            Repeater {
                id: bottomSectionRepeater
                model: Config.options.bar.layout.end
                delegate: VerticalElementSlot {
                    required property string modelData
                    required property int index
                    elementId: modelData
                    section: "end"
                    elementIndex: index
                    sectionList: Config.options.bar.layout.end
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }
}
