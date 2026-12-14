import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    property alias cfg_battery: batteryField.text
    property alias cfg_cells: cellsSpin.value
    property alias cfg_interval: intervalSpin.value

    QQC2.TextField {
        id: batteryField
        Kirigami.FormData.label: i18n("Battery device:")
    }
    QQC2.SpinBox {
        id: cellsSpin
        from: 1; to: 8
        Kirigami.FormData.label: i18n("Cells in series:")
    }
    QQC2.SpinBox {
        id: intervalSpin
        from: 2; to: 600
        Kirigami.FormData.label: i18n("Update interval (s):")
    }
}
