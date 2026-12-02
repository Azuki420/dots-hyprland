import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: barConfigPage
    forceWidth: true

        Process {
            id: taskManagerVarsProcess
            property var options: []
            running: true
            command: [
                "lua", "-e",
                "hl={env=function()end}; dofile(os.getenv('HOME')..'/.config/hypr/hyprland/variables.lua'); pcall(dofile, os.getenv('HOME')..'/.config/hypr/custom/variables.lua'); local s = taskManager or ''; for item in s:gmatch(\"'(.-)'\") do print(item) end"
            ]
            stdout: StdioCollector {
                onStreamFinished: {
                    const lines = text.split("\n").map(l => l.trim()).filter(l => l.length > 0);
                    taskManagerVarsProcess.options = lines.map(cmd => {
                        const shortLabel = cmd.includes("&&")
                            ? cmd.split("&&").pop().trim().split(/\s+/).pop()
                            : cmd.split(/\s+/)[0];
                        return { displayName: shortLabel, value: cmd };
                    });
                }
            }
        }

    ContentSection {
        icon: "notifications"
        title: Translation.tr("Notifications")
        ConfigSwitch {
            buttonIcon: "counter_2"
            text: Translation.tr("Unread indicator: show count")
            checked: Config.options.bar.indicators.notifications.showUnreadCount
            onCheckedChanged: {
                Config.options.bar.indicators.notifications.showUnreadCount = checked;
            }
        }
    }
    
    ContentSection {
        icon: "spoke"
        title: Translation.tr("Positioning")

        ConfigRow {
            ContentSubsection {
                title: Translation.tr("Bar position")
                Layout.fillWidth: true

                ConfigSelectionArray {
                    currentValue: (Config.options.bar.bottom ? 1 : 0) | (Config.options.bar.vertical ? 2 : 0)
                    onSelected: newValue => {
                        Config.options.bar.bottom = (newValue & 1) !== 0;
                        Config.options.bar.vertical = (newValue & 2) !== 0;
                    }
                    options: [
                        {
                            displayName: Translation.tr("Top"),
                            icon: "arrow_upward",
                            value: 0 // bottom: false, vertical: false
                        },
                        {
                            displayName: Translation.tr("Left"),
                            icon: "arrow_back",
                            value: 2 // bottom: false, vertical: true
                        },
                        {
                            displayName: Translation.tr("Bottom"),
                            icon: "arrow_downward",
                            value: 1 // bottom: true, vertical: false
                        },
                        {
                            displayName: Translation.tr("Right"),
                            icon: "arrow_forward",
                            value: 3 // bottom: true, vertical: true
                        }
                    ]
                }
            }
            ContentSubsection {
                title: Translation.tr("Automatically hide")
                Layout.fillWidth: false

                ConfigSelectionArray {
                    currentValue: Config.options.bar.autoHide.enable
                    onSelected: newValue => {
                        Config.options.bar.autoHide.enable = newValue; // Update local copy
                    }
                    options: [
                        {
                            displayName: Translation.tr("No"),
                            icon: "close",
                            value: false
                        },
                        {
                            displayName: Translation.tr("Yes"),
                            icon: "check",
                            value: true
                        }
                    ]
                }
            }
        }

        ConfigRow {
            
            ContentSubsection {
                title: Translation.tr("Corner style")
                Layout.fillWidth: true

                ConfigSelectionArray {
                    currentValue: Config.options.bar.cornerStyle
                    onSelected: newValue => {
                        Config.options.bar.cornerStyle = newValue; // Update local copy
                    }
                    options: [
                        {
                            displayName: Translation.tr("Hug"),
                            icon: "line_curve",
                            value: 0
                        },
                        {
                            displayName: Translation.tr("Float"),
                            icon: "page_header",
                            value: 1
                        },
                        {
                            displayName: Translation.tr("Rect"),
                            icon: "toolbar",
                            value: 2
                        }
                    ]
                }
            }

            ContentSubsection {
                title: Translation.tr("Group style")
                Layout.fillWidth: false

                ConfigSelectionArray {
                    currentValue: !Config.options.bar.borderless ? 0 : (Config.options.bar.showGroupSeparators ? 1 : 2)
                    onSelected: newValue => {
                        Config.options.bar.borderless = (newValue !== 0); // Update local copy
                        Config.options.bar.showGroupSeparators = (newValue === 1);
                    }
                    options: [
                        {
                            displayName: Translation.tr("Pills"),
                            icon: "location_chip",
                            value: 0
                        },
                        {
                            displayName: Translation.tr("Line-separated"),
                            icon: "split_scene",
                            value: 1
                        },
                        {
                            displayName: Translation.tr("None"),
                            icon: "block",
                            value: 2
                        }
                    ]
                }
            }
        }

        ConfigRow {
            Layout.fillWidth: true

            ConfigSpinBox {
                id: centerOffsetSpinBox
                icon: "vertical_align_center"
                text: Translation.tr("Center section offset (px)")
                value: Config.options.bar.centerOffset
                from: -600
                to: 600
                stepSize: 1
                ctrlStepSize: 10
                onValueChanged: {
                    Config.options.bar.centerOffset = value;
                }
            }

            RippleButton {
                enabled: Config.options.bar.centerOffset !== 0
                opacity: enabled ? 1.0 : 0.5
                implicitHeight: resetOffsetRow.implicitHeight + 12
                implicitWidth: resetOffsetRow.implicitWidth + 24
                buttonRadius: Appearance.rounding.small
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colLayer1Hover
                onClicked: {
                    Config.options.bar.centerOffset = 0;
                    centerOffsetSpinBox.value = 0;
                }

                RowLayout {
                    id: resetOffsetRow
                    anchors.centerIn: parent
                    spacing: 6
                    MaterialSymbol {
                        text: "restart_alt"
                        iconSize: Appearance.font.pixelSize.normal
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        text: Translation.tr("Reset to default")
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }
        }
    }

    ContentSection {
        id: elementOrderSection
        icon: "reorder"
        title: Translation.tr("Element order")

        readonly property var elementMeta: ({
            "appDrawer": { name: Translation.tr("App drawer"), icon: "apps", horizontalOnly: false },
            "activeWindow": { name: Translation.tr("Active window"), icon: "web_asset", horizontalOnly: true },
            "resources": { name: Translation.tr("Resources"), icon: "monitoring", horizontalOnly: false },
            "media": { name: Translation.tr("Currently playing"), icon: "music_note", horizontalOnly: false },
            "workspaces": { name: Translation.tr("Workspaces"), icon: "workspaces", horizontalOnly: false },
            "clock": { name: Translation.tr("Date / Clock"), icon: "schedule", horizontalOnly: false },
            "utilButtons": { name: Translation.tr("Utility buttons"), icon: "widgets", horizontalOnly: true },
            "battery": { name: Translation.tr("Battery"), icon: "battery_full", horizontalOnly: false },
            "weather": { name: Translation.tr("Weather"), icon: "cloud", horizontalOnly: false },
            "tray": { name: Translation.tr("System tray"), icon: "shelf_auto_hide", horizontalOnly: false },
            "indicators": { name: Translation.tr("Internet / Bluetooth & indicators"), icon: "wifi", horizontalOnly: false }
        })

        function moveElement(section, index, direction) {
            const sections = ["start", "center", "end"];
            const lists = {
                start: Array.from(Config.options.bar.layout.start),
                center: Array.from(Config.options.bar.layout.center),
                end: Array.from(Config.options.bar.layout.end)
            };
            const list = lists[section];
            const targetIndex = index + direction;

            if (targetIndex >= 0 && targetIndex < list.length) {
                const item = list.splice(index, 1)[0];
                list.splice(targetIndex, 0, item);
                Config.options.bar.layout[section] = list;
                return;
            }

            const secIdx = sections.indexOf(section);
            if (direction < 0 && secIdx > 0) {
                const prevSec = sections[secIdx - 1];
                const item = list.splice(index, 1)[0];
                lists[prevSec].push(item);
                Config.options.bar.layout[section] = list;
                Config.options.bar.layout[prevSec] = lists[prevSec];
            } else if (direction > 0 && secIdx < sections.length - 1) {
                const nextSec = sections[secIdx + 1];
                const item = list.splice(index, 1)[0];
                lists[nextSec].unshift(item);
                Config.options.bar.layout[section] = list;
                Config.options.bar.layout[nextSec] = lists[nextSec];
            }
        }

        function isElementEnabled(elementId) {
            if (elementId === "weather") return Config.options.bar.weather.enable;
            return !(Config.options.bar.layout.disabled ?? []).includes(elementId);
        }

        function setElementEnabled(elementId, enabled) {
            if (elementId === "weather") {
                Config.options.bar.weather.enable = enabled;
                return;
            }
            const disabled = Array.from(Config.options.bar.layout.disabled ?? []);
            const idx = disabled.indexOf(elementId);
            if (enabled && idx !== -1) {
                disabled.splice(idx, 1);
                Config.options.bar.layout.disabled = disabled;
            } else if (!enabled && idx === -1) {
                disabled.push(elementId);
                Config.options.bar.layout.disabled = disabled;
            }
        }

        function resetOrder() {
            Config.options.bar.layout.start = ["appDrawer", "activeWindow", "weather"];
            Config.options.bar.layout.center = ["resources", "media", "workspaces", "clock", "utilButtons", "battery"];
            Config.options.bar.layout.end = ["tray", "indicators"];
            Config.options.bar.layout.disabled = [];
        }

        component OrderSectionList: ContentSubsection {
            id: sub
            required property string sectionKey
            readonly property var itemsList: Array.from(Config.options.bar.layout[sectionKey])

            Repeater {
                model: sub.itemsList
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    readonly property var meta: elementOrderSection.elementMeta[modelData] ?? { name: modelData, icon: "widgets", horizontalOnly: false }
                    readonly property bool itemEnabled: elementOrderSection.isElementEnabled(modelData)

                    Layout.fillWidth: true
                    implicitHeight: rowLayout.implicitHeight + 10
                    radius: Appearance.rounding.small
                    color: Appearance.colors.colLayer1

                    RowLayout {
                        id: rowLayout
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 6
                            topMargin: 5
                            bottomMargin: 5
                        }
                        spacing: 8

                        MaterialSymbol {
                            text: meta.icon
                            iconSize: Appearance.font.pixelSize.large
                            color: Appearance.colors.colOnLayer1
                            opacity: itemEnabled ? 1.0 : 0.45
                        }

                        StyledText {
                            text: meta.name
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer1
                            opacity: itemEnabled ? 1.0 : 0.45
                            Layout.fillWidth: true
                        }

                        StyledText {
                            visible: meta.horizontalOnly
                            text: Translation.tr("Horizontal only")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }

                        StyledSwitch {
                            scale: 0.75
                            checked: itemEnabled
                            onClicked: elementOrderSection.setElementEnabled(modelData, checked)
                        }

                        RippleButton {
                            implicitWidth: 30
                            implicitHeight: 30
                            buttonRadius: Appearance.rounding.full
                            enabled: !(sub.sectionKey === "start" && index === 0)
                            onClicked: elementOrderSection.moveElement(sub.sectionKey, index, -1)
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "arrow_upward"
                                iconSize: Appearance.font.pixelSize.normal
                                color: Appearance.colors.colOnLayer1
                            }
                        }

                        RippleButton {
                            implicitWidth: 30
                            implicitHeight: 30
                            buttonRadius: Appearance.rounding.full
                            enabled: !(sub.sectionKey === "end" && index === sub.itemsList.length - 1)
                            onClicked: elementOrderSection.moveElement(sub.sectionKey, index, 1)
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "arrow_downward"
                                iconSize: Appearance.font.pixelSize.normal
                                color: Appearance.colors.colOnLayer1
                            }
                        }
                    }
                }
            }

            StyledText {
                visible: sub.itemsList.length === 0
                text: Translation.tr("No elements in this section")
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
                Layout.leftMargin: 8
            }
        }

        OrderSectionList {
            title: Translation.tr("Top / Left")
            sectionKey: "start"
        }

        OrderSectionList {
            title: Translation.tr("Center")
            sectionKey: "center"
        }

        OrderSectionList {
            title: Translation.tr("Bottom / Right")
            sectionKey: "end"
        }

        RippleButton {
            Layout.topMargin: 6
            implicitHeight: resetRow.implicitHeight + 12
            implicitWidth: resetRow.implicitWidth + 24
            buttonRadius: Appearance.rounding.small
            colBackground: Appearance.colors.colLayer1
            colBackgroundHover: Appearance.colors.colLayer1Hover
            onClicked: elementOrderSection.resetOrder()

            RowLayout {
                id: resetRow
                anchors.centerIn: parent
                spacing: 6
                MaterialSymbol {
                    text: "restart_alt"
                    iconSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colOnLayer1
                }
                StyledText {
                    text: Translation.tr("Reset to default")
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer1
                }
            }
        }
    }

    ContentSection {
        icon: "shelf_auto_hide"
        title: Translation.tr("Tray")

        ConfigSwitch {
            buttonIcon: "keep"
            text: Translation.tr('Make icons pinned by default')
            checked: Config.options.tray.invertPinnedItems
            onCheckedChanged: {
                Config.options.tray.invertPinnedItems = checked;
            }
        }
        
        ConfigSwitch {
            buttonIcon: "colors"
            text: Translation.tr('Tint icons')
            checked: Config.options.tray.monochromeIcons
            onCheckedChanged: {
                Config.options.tray.monochromeIcons = checked;
            }
        }
    }

    ContentSection {
        icon: "widgets"
        title: Translation.tr("Utility buttons")

        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "content_cut"
                text: Translation.tr("Screen snip")
                checked: Config.options.bar.utilButtons.showScreenSnip
                onCheckedChanged: {
                    Config.options.bar.utilButtons.showScreenSnip = checked;
                }
            }
            ConfigSwitch {
                buttonIcon: "colorize"
                text: Translation.tr("Color picker")
                checked: Config.options.bar.utilButtons.showColorPicker
                onCheckedChanged: {
                    Config.options.bar.utilButtons.showColorPicker = checked;
                }
            }
        }
        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "keyboard"
                text: Translation.tr("Keyboard toggle")
                checked: Config.options.bar.utilButtons.showKeyboardToggle
                onCheckedChanged: {
                    Config.options.bar.utilButtons.showKeyboardToggle = checked;
                }
            }
            ConfigSwitch {
                buttonIcon: "mic"
                text: Translation.tr("Mic toggle")
                checked: Config.options.bar.utilButtons.showMicToggle
                onCheckedChanged: {
                    Config.options.bar.utilButtons.showMicToggle = checked;
                }
            }
        }
        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "dark_mode"
                text: Translation.tr("Dark/Light toggle")
                checked: Config.options.bar.utilButtons.showDarkModeToggle
                onCheckedChanged: {
                    Config.options.bar.utilButtons.showDarkModeToggle = checked;
                }
            }
            ConfigSwitch {
                buttonIcon: "speed"
                text: Translation.tr("Performance Profile toggle")
                checked: Config.options.bar.utilButtons.showPerformanceProfileToggle
                onCheckedChanged: {
                    Config.options.bar.utilButtons.showPerformanceProfileToggle = checked;
                }
            }
        }
        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "videocam"
                text: Translation.tr("Record")
                checked: Config.options.bar.utilButtons.showScreenRecord
                onCheckedChanged: {
                    Config.options.bar.utilButtons.showScreenRecord = checked;
                }
            }
        }
    }

    ContentSection {
        icon: "cloud"
        title: Translation.tr("Weather")
        ConfigSwitch {
            buttonIcon: "check"
            text: Translation.tr("Enable")
            checked: Config.options.bar.weather.enable
            onCheckedChanged: {
                Config.options.bar.weather.enable = checked;
            }
        }

        ContentSubsection {
            title: Translation.tr("Location")
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.bar.weather.locationMode
                onSelected: newValue => {
                    Config.options.bar.weather.locationMode = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Auto"),
                        icon: "auto_awesome",
                        value: "auto"
                    },
                    {
                        displayName: Translation.tr("Custom"),
                        icon: "location_on",
                        value: "custom"
                    }
                ]
            }
        }

        MaterialTextArea {
            visible: Config.options.bar.weather.locationMode === "custom"
            Layout.fillWidth: true
            placeholderText: Translation.tr("City name")
            text: Config.options.bar.weather.city
            wrapMode: TextEdit.Wrap
            onTextChanged: {
                Config.options.bar.weather.city = text;
            }
        }

        ContentSubsection {
            title: Translation.tr("Forecast website")
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.bar.weather.forecastProvider
                onSelected: newValue => {
                    Config.options.bar.weather.forecastProvider = newValue;
                }
                options: [
                    {
                        displayName: "Google",
                        icon: "search",
                        value: "google"
                    },
                    {
                        displayName: "wttr.in",
                        icon: "terminal",
                        value: "wttr"
                    },
                    {
                        displayName: "AccuWeather",
                        icon: "wb_sunny",
                        value: "accuweather"
                    },
                    {
                        displayName: "Windy",
                        icon: "air",
                        value: "windy"
                    },
                    {
                        displayName: Translation.tr("Custom"),
                        icon: "link",
                        value: "custom"
                    }
                ]
            }
        }

        MaterialTextArea {
            visible: Config.options.bar.weather.forecastProvider === "custom"
            Layout.fillWidth: true
            placeholderText: Translation.tr("Custom URL (use {city} for location)")
            text: Config.options.bar.weather.forecastUrl
            wrapMode: TextEdit.Wrap
            onTextChanged: {
                Config.options.bar.weather.forecastUrl = text;
            }
        }
    }

    ContentSection {
        icon: "monitoring"
        title: Translation.tr("Resources")

        ResourceClickConfig {
            Layout.fillWidth: true
            title: Translation.tr("Left click")
            modeValue: Config.options.bar.resources.leftClickMode
            variableValue: Config.options.bar.resources.leftClickVariable
            commandValue: Config.options.bar.resources.leftClickCommand
            placeholderCommand: "missioncenter"
            onModeSelected: val => { Config.options.bar.resources.leftClickMode = val; }
            onVariableSelected: val => { Config.options.bar.resources.leftClickVariable = val; }
            onCommandUpdated: val => { Config.options.bar.resources.leftClickCommand = val; }
        }

        ResourceClickConfig {
            Layout.fillWidth: true
            title: Translation.tr("Right click")
            modeValue: Config.options.bar.resources.rightClickMode
            variableValue: Config.options.bar.resources.rightClickVariable
            commandValue: Config.options.bar.resources.rightClickCommand
            placeholderCommand: "htop"
            onModeSelected: val => { Config.options.bar.resources.rightClickMode = val; }
            onVariableSelected: val => { Config.options.bar.resources.rightClickVariable = val; }
            onCommandUpdated: val => { Config.options.bar.resources.rightClickCommand = val; }
        }
    }

    ContentSection {
        icon: "workspaces"
        title: Translation.tr("Workspaces")

        ConfigSwitch {
            buttonIcon: "counter_1"
            text: Translation.tr('Always show numbers')
            checked: Config.options.bar.workspaces.alwaysShowNumbers
            onCheckedChanged: {
                Config.options.bar.workspaces.alwaysShowNumbers = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "award_star"
            text: Translation.tr('Show app icons')
            checked: Config.options.bar.workspaces.showAppIcons
            onCheckedChanged: {
                Config.options.bar.workspaces.showAppIcons = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "colors"
            text: Translation.tr('Tint app icons')
            checked: Config.options.bar.workspaces.monochromeIcons
            onCheckedChanged: {
                Config.options.bar.workspaces.monochromeIcons = checked;
            }
        }

        ConfigSpinBox {
            icon: "view_column"
            text: Translation.tr("Workspaces shown")
            value: Config.options.bar.workspaces.shown
            from: 1
            to: 30
            stepSize: 1
            onValueChanged: {
                Config.options.bar.workspaces.shown = value;
            }
        }

        ConfigSpinBox {
            icon: "touch_long"
            text: Translation.tr("Number show delay when pressing Super (ms)")
            value: Config.options.bar.workspaces.showNumberDelay
            from: 0
            to: 1000
            stepSize: 50
            onValueChanged: {
                Config.options.bar.workspaces.showNumberDelay = value;
            }
        }

        ContentSubsection {
            title: Translation.tr("Number style")

            ConfigSelectionArray {
                currentValue: JSON.stringify(Config.options.bar.workspaces.numberMap)
                onSelected: newValue => {
                    Config.options.bar.workspaces.numberMap = JSON.parse(newValue)
                }
                options: [
                    {
                        displayName: Translation.tr("Normal"),
                        icon: "timer_10",
                        value: '[]'
                    },
                    {
                        displayName: Translation.tr("Han chars"),
                        icon: "square_dot",
                        value: '["一","二","三","四","五","六","七","八","九","十","十一","十二","十三","十四","十五","十六","十七","十八","十九","二十"]'
                    },
                    {
                        displayName: Translation.tr("Roman"),
                        icon: "account_balance",
                        value: '["I","II","III","IV","V","VI","VII","VIII","IX","X","XI","XII","XIII","XIV","XV","XVI","XVII","XVIII","XIX","XX"]'
                    }
                ]
            }
        }
    }

    ContentSection {
        icon: "tooltip"
        title: Translation.tr("Tooltips")
        ConfigSwitch {
            buttonIcon: "ads_click"
            text: Translation.tr("Click to show")
            checked: Config.options.bar.tooltips.clickToShow
            onCheckedChanged: {
                Config.options.bar.tooltips.clickToShow = checked;
            }
        }
    }

    component ResourceClickConfig: ColumnLayout {
        id: clickConfig
        required property string title
        required property string modeValue
        required property string variableValue
        required property string commandValue
        required property string placeholderCommand
        signal modeSelected(string val)
        signal variableSelected(string val)
        signal commandUpdated(string val)

        spacing: 8

        Timer {
            id: commandDebounce
            interval: 600
            repeat: false
            onTriggered: clickConfig.commandUpdated(commandInput.text.trim())
        }

        ContentSubsection {
            title: clickConfig.title
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: clickConfig.modeValue
                onSelected: newValue => clickConfig.modeSelected(newValue)
                options: [
                    { displayName: Translation.tr("Variables"), icon: "code", value: "variable" },
                    { displayName: Translation.tr("Custom"), icon: "terminal", value: "custom" }
                ]
            }
        }

        ConfigSelectionArray {
            visible: clickConfig.modeValue === "variable"
            Layout.fillWidth: true
            currentValue: clickConfig.variableValue
            onSelected: newValue => clickConfig.variableSelected(newValue)
            options: taskManagerVarsProcess.options
        }

        MaterialTextArea {
            id: commandInput
            visible: clickConfig.modeValue === "custom"
            Layout.fillWidth: true
            placeholderText: text.length > 0 ? "" : clickConfig.placeholderCommand
            wrapMode: TextEdit.Wrap
            Component.onCompleted: text = clickConfig.commandValue ?? ""
            onTextChanged: {
                if (text.trim() !== (clickConfig.commandValue ?? "")) {
                    commandDebounce.restart();
                }
            }
        }
    }
}
