import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import "curve.js" as Curve

ColumnLayout {
    property var r   // the root applet
    spacing: Kirigami.Units.largeSpacing

    PlasmaComponents.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        text: i18n("Best guess for your battery: <b>%1 cells in series, %2</b><br><i>(%3)</i>",
                   r.detected.cells, Curve.chemNames[r.detected.chem], r.detected.reason)
        textFormat: Text.StyledText
    }
    PlasmaComponents.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: i18n("This is only a guess from sysfs data. If the percentage looks wrong, override it below.")
    }

    Kirigami.FormLayout {
        Layout.fillWidth: true

        PlasmaComponents.ComboBox {
            Kirigami.FormData.label: i18n("Cells in series:")
            model: [i18n("Auto (%1)", r.detected.cells), "1", "2", "3", "4", "5", "6", "7", "8"]
            currentIndex: Plasmoid.configuration.cells   // 0 = auto, otherwise equals the number
            onActivated: Plasmoid.configuration.cells = currentIndex
        }
        PlasmaComponents.ComboBox {
            Kirigami.FormData.label: i18n("Cell type:")
            readonly property var keys: ["auto", "liion", "lihv"]
            model: [i18n("Auto (%1)", Curve.chemNames[r.detected.chem]), Curve.chemNames["liion"], Curve.chemNames["lihv"]]
            currentIndex: Math.max(0, keys.indexOf(Plasmoid.configuration.chemistry))
            onActivated: Plasmoid.configuration.chemistry = keys[currentIndex]
        }
        PlasmaComponents.ComboBox {
            Kirigami.FormData.label: i18n("Battery:")
            visible: r.batteries.length > 1
            model: [i18n("Auto (%1)", r.batteries[0] || "?")].concat(r.batteries)
            currentIndex: Math.max(0, r.batteries.indexOf(Plasmoid.configuration.battery) + 1)
            onActivated: Plasmoid.configuration.battery = currentIndex === 0 ? "" : r.batteries[currentIndex - 1]
        }
        PlasmaComponents.Label {
            Kirigami.FormData.label: i18n("Battery:")
            visible: r.batteries.length <= 1
            text: r.device ? i18n("%1 (detected)", r.device) : i18n("none found")
        }
        QQC2.SpinBox {
            Kirigami.FormData.label: i18n("Update interval (s):")
            from: 2; to: 600
            value: Plasmoid.configuration.interval
            onValueModified: Plasmoid.configuration.interval = value
        }
    }
    PlasmaComponents.Button {
        text: i18n("Reset to detected")
        icon.name: "edit-undo"
        onClicked: { Plasmoid.configuration.cells = 0; Plasmoid.configuration.chemistry = "auto"; }
    }
    Item { Layout.fillHeight: true }
}
