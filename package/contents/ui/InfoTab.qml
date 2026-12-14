import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

ColumnLayout {
    property var r   // the root applet
    spacing: Kirigami.Units.smallSpacing

    PlasmaComponents.Label {
        Layout.alignment: Qt.AlignHCenter
        text: r.label
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 3
    }
    PlasmaComponents.ProgressBar {
        Layout.fillWidth: true
        from: 0; to: 100
        value: r.realPercent
    }
    PlasmaComponents.Label {
        Layout.alignment: Qt.AlignHCenter
        text: r.stateText
        font.bold: true
    }
    GridLayout {
        columns: 2
        Layout.fillWidth: true
        PlasmaComponents.Label { text: i18n("Pack voltage") }
        PlasmaComponents.Label { text: r.voltage.toFixed(3) + " V" }
        PlasmaComponents.Label { text: i18n("Per cell (%1 cells)", r.cells) }
        PlasmaComponents.Label { text: r.cellVoltage.toFixed(3) + " V" }
        PlasmaComponents.Label { text: i18n("OS reports") }
        PlasmaComponents.Label { text: r.osCapacity + "% (" + r.status + ")" }
        PlasmaComponents.Label { text: i18n("Current") }
        PlasmaComponents.Label { text: (r.signedCurrent > 0 ? "+" : "") + r.signedCurrent.toFixed(2) + " A" }
        PlasmaComponents.Label { text: i18n("Power") }
        PlasmaComponents.Label { text: (r.powerW > 0 ? "+" : "") + r.powerW.toFixed(1) + " W" }
        PlasmaComponents.Label { text: i18n("AC adapter") }
        PlasmaComponents.Label { text: r.acOnline ? i18n("connected") : i18n("not connected") }
        PlasmaComponents.Label { text: i18n("Charge limit profile") }
        PlasmaComponents.Label { text: r.profile === "" ? i18n("n/a") : r.profile + (r.limitActive ? i18n(" (80% limit)") : "") }
        PlasmaComponents.Label { text: i18n("Capacity vs. design") }
        PlasmaComponents.Label { text: r.health >= 0 ? r.health.toFixed(1) + " %" : i18n("n/a") }
    }
    PlasmaComponents.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        visible: !r.atRest
        text: i18n("Battery is charging/discharging, so voltage is skewed. Value is only a rough estimate (~).")
    }
    Item { Layout.fillHeight: true }
}
