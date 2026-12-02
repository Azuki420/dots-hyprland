import qs.services
import qs.modules.common
import qs.modules.common.functions
import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules.ii.bar as Bar

MouseArea {
    id: root
    property bool alwaysShowAllResources: false
    implicitHeight: columnLayout.implicitHeight
    implicitWidth: columnLayout.implicitWidth
    hoverEnabled: !Config.options.bar.tooltips.clickToShow
    acceptedButtons: Qt.LeftButton | Qt.RightButton

    onClicked: event => {
        if (event.button === Qt.LeftButton) {
            Session.launchAppAction(
                Config.options.bar.resources.leftClickMode,
                Config.options.bar.resources.leftClickVariable,
                Config.options.bar.resources.leftClickCommand,
                "missioncenter"
            );
        } else if (event.button === Qt.RightButton) {
            Session.launchAppAction(
                Config.options.bar.resources.rightClickMode,
                Config.options.bar.resources.rightClickVariable,
                Config.options.bar.resources.rightClickCommand,
                `${Config.options.apps.terminal} -e htop`
            );
        }
    }

    ColumnLayout {
        id: columnLayout
        spacing: 10
        anchors.fill: parent

        Resource {
            Layout.alignment: Qt.AlignHCenter
            iconName: "planner_review"
            percentage: ResourceUsage.cpuUsage
            warningThreshold: Config.options.bar.resources.cpuWarningThreshold
        }

        Resource {
            Layout.alignment: Qt.AlignHCenter
            iconName: "memory"
            percentage: ResourceUsage.memoryUsedPercentage
            warningThreshold: Config.options.bar.resources.memoryWarningThreshold
        }

        Resource {
            Layout.alignment: Qt.AlignHCenter
            iconName: "swap_horiz"
            percentage: ResourceUsage.swapUsedPercentage
            warningThreshold: Config.options.bar.resources.swapWarningThreshold
        }

    }

    Bar.ResourcesPopup {
        hoverTarget: root
    }
}
