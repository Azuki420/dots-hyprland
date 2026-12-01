pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.widgets
import qs.services
import Quickshell
import QtQuick
import QtQuick.Layouts

MouseArea {
    id: root
    property bool vertical: false
    property bool hovered: false
    implicitWidth: root.vertical ? (gridLayout.implicitWidth + 4) : (gridLayout.implicitWidth + 10 * 2)
    implicitHeight: root.vertical ? (gridLayout.implicitHeight + 6) : Appearance.sizes.barHeight

    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: !Config.options.bar.tooltips.clickToShow

    onPressed: (mouse) => {
        if (mouse.button === Qt.LeftButton) {
            Weather.openForecastInBrowser();
        } else if (mouse.button === Qt.RightButton) {
            Weather.getData();
            Quickshell.execDetached(["notify-send", 
                Translation.tr("Weather"), 
                Translation.tr("Refreshing (manually triggered)")
                , "-a", "Shell"
            ])
            mouse.accepted = false
        }
    }

    GridLayout {
        id: gridLayout
        anchors.centerIn: parent
        columns: root.vertical ? 1 : 2
        rowSpacing: 2
        columnSpacing: 6

        MaterialSymbol {
            Layout.row: root.vertical ? 1 : 0
            Layout.column: 0
            Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
            fill: 0
            text: Icons.getWeatherIcon(Weather.data.wCode, Weather.isNight) ?? "cloud"
            iconSize: Appearance.font.pixelSize.large
            color: Appearance.colors.colOnLayer1
        }

        StyledText {
            Layout.row: 0
            Layout.column: root.vertical ? 0 : 1
            Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            visible: true
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer1
            text: Weather.data?.temp ?? "--°"
        }
    }

    WeatherPopup {
        id: weatherPopup
        hoverTarget: root
    }
}
