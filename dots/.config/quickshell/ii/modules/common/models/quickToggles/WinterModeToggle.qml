import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Snow mode")

    toggled: Config.options?.winterMode.enable ?? false
    icon: "ac_unit"
    mainAction: () => {
        Config.options.winterMode.enable = !Config.options.winterMode.enable;
    }
    tooltipText: Translation.tr("Snow mode")
}
