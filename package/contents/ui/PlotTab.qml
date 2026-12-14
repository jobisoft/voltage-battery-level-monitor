import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

ColumnLayout {
    property var r   // the root applet
    spacing: Kirigami.Units.smallSpacing

    RowLayout {
        Layout.fillWidth: true
        PlasmaComponents.ComboBox {
            Layout.fillWidth: true
            model: [i18n("Cell voltage"), i18n("Charge (estimate)"), i18n("Power (abs.)")]
            currentIndex: ["cell", "percent", "power"].indexOf(r.graphMode)
            onActivated: r.graphMode = ["cell", "percent", "power"][currentIndex]
        }
        PlasmaComponents.ComboBox {
            model: [i18n("1 h"), i18n("6 h"), i18n("24 h")]
            currentIndex: [3600, 21600, 86400].indexOf(r.graphWindow)
            onActivated: r.graphWindow = [3600, 21600, 86400][currentIndex]
        }
    }
    HistoryGraph {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        points: r.history
        cells: r.cells
        chem: r.chem
        mode: r.graphMode
        windowSec: r.graphWindow
        maxGapSec: Math.max(600, 3 * r.pollInterval)
    }
}
