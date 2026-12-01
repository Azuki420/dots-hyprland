import qs.modules.ii.bar.weather
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Bar content region
    id: root

    property var screen: root.QsWindow.window?.screen
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)

    function sectionNaturalWidth(repeater, spacing) {
        let total = 0;
        let visibleCount = 0;
        for (let i = 0; i < repeater.count; i++) {
            const item = repeater.itemAt(i);
            if (!item || !item.visible) continue;
            if (visibleCount > 0) total += spacing;
            total += item.implicitWidth;
            visibleCount++;
        }
        return total;
    }

    readonly property real autoCenterOffset: {
        const total = root.width;
        const c = middleSection.width;
        const s = sectionNaturalWidth(leftSectionRepeater, leftSectionRowLayout.spacing);
        const e = sectionNaturalWidth(rightSectionRepeater, rightSectionRowLayout.spacing);
        const gap = (Config.options?.bar.borderless ?? false) ? 0 : 4;
        if (total <= 0) return 0;
        const minOff = s + gap - (total - c) / 2;
        const maxOff = (total - c) / 2 - e - gap;
        if (minOff > maxOff) return Math.round((minOff + maxOff) / 2);
        return Math.round(Math.max(minOff, Math.min(maxOff, 0)));
    }
    readonly property real effectiveCenterOffset: autoCenterOffset + (Config.options?.bar.centerOffset ?? 0)
    property real useShortenedForm: (Appearance.sizes.barHellaShortenScreenWidthThreshold >= screen?.width) ? 2 : (Appearance.sizes.barShortenScreenWidthThreshold >= screen?.width) ? 1 : 0
    readonly property int centerSideModuleWidth: (useShortenedForm == 2) ? Appearance.sizes.barCenterSideModuleWidthHellaShortened : (useShortenedForm == 1) ? Appearance.sizes.barCenterSideModuleWidthShortened : Appearance.sizes.barCenterSideModuleWidth

    component VerticalBarSeparator: Rectangle {
        Layout.topMargin: Appearance.sizes.baseBarHeight / 3
        Layout.bottomMargin: Appearance.sizes.baseBarHeight / 3
        Layout.fillHeight: true
        implicitWidth: 1
        color: Appearance.colors.colOutlineVariant
    }

    function isElementVisible(elementId) {
        if ((Config.options?.bar.layout.disabled ?? []).includes(elementId)) return false;
        switch (elementId) {
            case "appDrawer":
            case "resources":
            case "workspaces":
            case "clock":
            case "indicators":
                return true;
            case "activeWindow":
                return root.useShortenedForm === 0;
            case "media":
                return root.useShortenedForm < 2;
            case "utilButtons":
                return Config.options.bar.verbose && root.useShortenedForm === 0;
            case "battery":
                return root.useShortenedForm < 2 && Battery.available;
            case "weather":
                return Config.options.bar.weather.enable;
            case "tray":
                return root.useShortenedForm === 0;
            default:
                return false;
        }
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

    function sectionHasExpanding(list) {
        if (!list) return false;
        return root.useShortenedForm === 0 && list.includes("activeWindow");
    }

    component HorizontalElementSlot: Item {
        id: slot
        required property string elementId
        required property string section
        required property int elementIndex
        required property var sectionList

        readonly property bool elementVisible: root.isElementVisible(elementId)
        readonly property bool isFirst: !root.hasPreviousVisible(sectionList, elementIndex)
        readonly property bool isLast: root.isLastVisible(sectionList, elementIndex)
        readonly property bool showSeparator: section === "center" && (Config.options?.bar.borderless ?? false) && (Config.options?.bar.showGroupSeparators ?? true) && !isFirst
        readonly property real leftPad: {
            if (elementId === "appDrawer" && section === "start" && isFirst)
                return Appearance.rounding.screenRounding;
            if (elementId === "activeWindow" && section === "start")
                return 10 + (isFirst ? Appearance.rounding.screenRounding : 0);
            return 0;
        }
        readonly property real rightPad: {
            if (elementId === "indicators" && section === "end" && isLast)
                return Appearance.rounding.screenRounding;
            if (elementId === "activeWindow" && section === "start")
                return Appearance.rounding.screenRounding;
            return 0;
        }

        visible: elementVisible
        implicitHeight: Appearance.sizes.baseBarHeight
        implicitWidth: elementVisible ? ((showSeparator ? separator.implicitWidth + 4 : 0) + (loader.item ? (elementId === "activeWindow" && section === "center" ? Math.min(loader.item.implicitWidth, 240) : loader.item.implicitWidth) : 0) + leftPad + rightPad) : 0

        Rectangle {
            id: separator
            visible: slot.showSeparator
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                topMargin: Appearance.sizes.baseBarHeight / 3
                bottomMargin: Appearance.sizes.baseBarHeight / 3
            }
            width: 1
            implicitWidth: 1
            color: Appearance.colors.colOutlineVariant
        }

        Loader {
            id: loader
            active: slot.elementVisible
            anchors {
                left: separator.visible ? separator.right : parent.left
                leftMargin: (separator.visible ? 4 : 0) + slot.leftPad
                right: slot.elementId === "activeWindow" ? parent.right : undefined
                rightMargin: slot.elementId === "activeWindow" ? slot.rightPad : 0
                verticalCenter: parent.verticalCenter
            }
            height: slot.elementId === "activeWindow" || slot.elementId === "tray" ? parent.height : undefined
            sourceComponent: {
                switch (slot.elementId) {
                    case "appDrawer": return appDrawerComp;
                    case "activeWindow": return activeWindowComp;
                    case "resources": return resourcesComp;
                    case "media": return mediaComp;
                    case "workspaces": return workspacesComp;
                    case "clock": return clockComp;
                    case "utilButtons": return utilButtonsComp;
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
        LeftSidebarButton {
            colBackground: ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
        }
    }

    Component {
        id: activeWindowComp
        ActiveWindow {}
    }

    Component {
        id: resourcesComp
        BarGroup {
            Resources {
                alwaysShowAllResources: root.useShortenedForm === 2
                Layout.fillWidth: root.useShortenedForm === 2
            }
        }
    }

    Component {
        id: mediaComp
        BarGroup {
            Media {
                Layout.fillWidth: true
            }
        }
    }

    Component {
        id: workspacesComp
        BarGroup {
            padding: workspacesWidget.widgetPadding

            Workspaces {
                id: workspacesWidget
                Layout.fillHeight: true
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
        MouseArea {
            implicitWidth: clockGroup.implicitWidth
            implicitHeight: clockGroup.implicitHeight
            onPressed: {
                GlobalStates.sidebarOpen = !GlobalStates.sidebarOpen;
            }
            BarGroup {
                id: clockGroup
                ClockWidget {
                    showDate: (Config.options.bar.verbose && root.useShortenedForm < 2)
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                }
            }
        }
    }

    Component {
        id: utilButtonsComp
        BarGroup {
            UtilButtons {
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }

    Component {
        id: batteryComp
        BarGroup {
            BatteryIndicator {
                Layout.alignment: Qt.AlignVCenter
            }
        }
    }

    Component {
        id: weatherComp
        BarGroup {
            WeatherBar {}
        }
    }

    Component {
        id: trayComp
        SysTray {
            invertSide: Config?.options.bar.bottom
        }
    }

    Component {
        id: indicatorsComp
        RippleButton { // Sidebar button
            id: sidebarButton

            implicitWidth: indicatorsRowLayout.implicitWidth + 10 * 2
            implicitHeight: indicatorsRowLayout.implicitHeight + 5 * 2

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

            RowLayout {
                id: indicatorsRowLayout
                anchors.centerIn: parent
                property real realSpacing: 15
                spacing: 0

                Revealer {
                    reveal: Audio.sink?.audio?.muted ?? false
                    Layout.fillHeight: true
                    Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                    Behavior on Layout.rightMargin {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    MaterialSymbol {
                        text: "volume_off"
                        iconSize: Appearance.font.pixelSize.larger
                        color: sidebarButton.colText
                    }
                }
                Revealer {
                    reveal: Audio.source?.audio?.muted ?? false
                    Layout.fillHeight: true
                    Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                    Behavior on Layout.rightMargin {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    MaterialSymbol {
                        text: "mic_off"
                        iconSize: Appearance.font.pixelSize.larger
                        color: sidebarButton.colText
                    }
                }
                HyprlandXkbIndicator {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: indicatorsRowLayout.realSpacing
                    color: sidebarButton.colText
                }
                Revealer {
                    reveal: Notifications.silent || Notifications.unread > 0
                    Layout.fillHeight: true
                    Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                    implicitHeight: reveal ? notificationUnreadCount.implicitHeight : 0
                    implicitWidth: reveal ? notificationUnreadCount.implicitWidth : 0
                    Behavior on Layout.rightMargin {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    NotificationUnreadCount {
                        id: notificationUnreadCount
                    }
                }
                MaterialSymbol {
                    text: Network.materialSymbol
                    iconSize: Appearance.font.pixelSize.larger
                    color: sidebarButton.colText
                }
                MaterialSymbol {
                    Layout.leftMargin: indicatorsRowLayout.realSpacing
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
        active: Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1 && Config.options.bar.floatStyleShadow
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

    FocusedScrollMouseArea { // Left side | scroll to change brightness
        id: barLeftSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: middleSection.left
        }
        implicitWidth: leftSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onPressed: event => {
            if (event.button === Qt.LeftButton)
                GlobalStates.appDrawerOpen = !GlobalStates.appDrawerOpen;
        }

        // Visual content
        ScrollHint {
            reveal: barLeftSideMouseArea.hovered
            icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
            tooltipText: Translation.tr("Scroll to change brightness")
            side: "left"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: leftSectionRowLayout
            anchors.fill: parent
            spacing: 4

            Repeater {
                id: leftSectionRepeater
                model: Config.options.bar.layout.start
                delegate: HorizontalElementSlot {
                    required property string modelData
                    required property int index
                    elementId: modelData
                    section: "start"
                    elementIndex: index
                    sectionList: Config.options.bar.layout.start
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: modelData === "activeWindow"
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !root.sectionHasExpanding(Config.options.bar.layout.start)
            }
        }
    }

    Row { // Middle section
        id: middleSection
        anchors {
            top: parent.top
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            horizontalCenterOffset: root.effectiveCenterOffset
        }
        spacing: 4

        Repeater {
            model: Config.options.bar.layout.center
            delegate: HorizontalElementSlot {
                required property string modelData
                required property int index
                elementId: modelData
                section: "center"
                elementIndex: index
                sectionList: Config.options.bar.layout.center
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    FocusedScrollMouseArea { // Right side | scroll to change volume
        id: barRightSideMouseArea

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: middleSection.right
            right: parent.right
        }
        implicitWidth: rightSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight

        onScrollDown: Audio.decrementVolume();
        onScrollUp: Audio.incrementVolume();
        onMovedAway: GlobalStates.osdVolumeOpen = false;
        onPressed: event => {
            if (event.button === Qt.LeftButton) {
                GlobalStates.sidebarOpen = !GlobalStates.sidebarOpen;
            }
        }

        // Visual content
        ScrollHint {
            reveal: barRightSideMouseArea.hovered
            icon: "volume_up"
            tooltipText: Translation.tr("Scroll to change volume")
            side: "right"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: rightSectionRowLayout
            anchors.fill: parent
            spacing: 5

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !root.sectionHasExpanding(Config.options.bar.layout.end)
            }

            Repeater {
                id: rightSectionRepeater
                model: Config.options.bar.layout.end
                delegate: HorizontalElementSlot {
                    required property string modelData
                    required property int index
                    elementId: modelData
                    section: "end"
                    elementIndex: index
                    sectionList: Config.options.bar.layout.end
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: modelData === "activeWindow"
                }
            }
        }
    }
}
