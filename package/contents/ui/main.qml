import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami
import "curve.js" as Curve

PlasmoidItem {
    id: root

    property real voltage: 0        // pack voltage in V
    property real current: 0        // A, signed by status
    property string status: ""
    property int osCapacity: -1
    property bool ready: false

    readonly property int cells: Plasmoid.configuration.cells
    readonly property real cellVoltage: cells > 0 ? voltage / cells : 0
    readonly property real realPercent: Curve.percent(cellVoltage)
    // Voltage only reflects charge when the battery is at rest.
    readonly property bool atRest: Math.abs(current) < 0.15
    readonly property string label: ready ? (atRest ? "" : "~") + Math.round(realPercent) + "%" : "…"

    toolTipMainText: i18n("Real charge (from voltage)")
    toolTipSubText: ready
        ? i18n("%1 V (%2 V/cell) – OS reports %3%", voltage.toFixed(3), cellVoltage.toFixed(3), osCapacity)
        : i18n("Reading…")

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var out = data["stdout"] || "";
            var m = {};
            out.split("\n").forEach(l => { var i = l.indexOf("="); if (i > 0) m[l.slice(0, i)] = l.slice(i + 1).trim(); });
            if (m.voltage_now) {
                root.voltage = parseInt(m.voltage_now) / 1e6;
                var c = Math.abs(parseInt(m.current_now || "0")) / 1e6;
                root.current = c;
                root.status = m.status || "";
                root.osCapacity = parseInt(m.capacity || "-1");
                root.ready = true;
            }
            disconnectSource(source);
        }
    }

    function poll() {
        var d = "/sys/class/power_supply/" + Plasmoid.configuration.battery.replace(/[^A-Za-z0-9_.-]/g, "");
        exec.connectSource("for f in voltage_now current_now status capacity; do echo \"$f=$(cat " + d + "/$f 2>/dev/null)\"; done");
    }

    Timer {
        interval: Plasmoid.configuration.interval * 1000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.poll()
    }

    preferredRepresentation: compactRepresentation

    compactRepresentation: MouseArea {
        Layout.minimumWidth: row.implicitWidth
        Layout.preferredWidth: row.implicitWidth
        onClicked: root.expanded = !root.expanded

        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing
            Kirigami.Icon {
                source: "battery-full-symbolic"
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
            }
            PlasmaComponents.Label { text: root.label }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 9
        spacing: Kirigami.Units.smallSpacing

        PlasmaComponents.Label {
            Layout.alignment: Qt.AlignHCenter
            text: root.label
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 3
        }
        PlasmaComponents.ProgressBar {
            Layout.fillWidth: true
            from: 0; to: 100
            value: root.realPercent
        }
        GridLayout {
            columns: 2
            Layout.fillWidth: true
            PlasmaComponents.Label { text: i18n("Pack voltage") }
            PlasmaComponents.Label { text: root.voltage.toFixed(3) + " V" }
            PlasmaComponents.Label { text: i18n("Per cell (%1 cells)", root.cells) }
            PlasmaComponents.Label { text: root.cellVoltage.toFixed(3) + " V" }
            PlasmaComponents.Label { text: i18n("OS reports") }
            PlasmaComponents.Label { text: root.osCapacity + "% (" + root.status + ")" }
            PlasmaComponents.Label { text: i18n("Current") }
            PlasmaComponents.Label { text: root.current.toFixed(2) + " A" }
        }
        PlasmaComponents.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.7
            visible: !root.atRest
            text: i18n("Battery is charging/discharging, so voltage is skewed. Value is only a rough estimate (~).")
        }
    }
}
