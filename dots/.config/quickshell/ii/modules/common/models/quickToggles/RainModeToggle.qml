import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Rain mode")

    toggled: Config.options?.rainMode.enable ?? false
    icon: (Config.options?.rainMode.thunderstorm ?? false) ? "thunderstorm" : "rainy"
    mainAction: () => {
        Config.options.rainMode.enable = !Config.options.rainMode.enable;
    }
    altAction: () => {
        Config.options.rainMode.thunderstorm = !Config.options.rainMode.thunderstorm;
    }
    tooltipText: Translation.tr("Rain mode (Right-click for thunderstorm)")
}
