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
    property bool acOnline: false
    property string profile: ""
    property real chargeFull: 0
    property real chargeFullDesign: 0

    // ---- history (persisted as CSV: epoch,packVolt,signedAmp) ----
    readonly property string histDir: "$HOME/.local/state/voltage-battery-level-monitor"
    readonly property string histFile: histDir + "/history.csv"
    readonly property int keepSec: 86400
    property var history: []
    property int sampleCount: 0
    property int graphWindow: 86400
    property string graphMode: "cell"
    property bool ready: false

    readonly property int cells: Plasmoid.configuration.cells
    readonly property real cellVoltage: cells > 0 ? voltage / cells : 0
    readonly property real realPercent: Curve.percent(cellVoltage)
    // Voltage only reflects charge when the battery is at rest.
    readonly property bool atRest: Math.abs(current) < 0.15
    // signed: + charging, - discharging
    readonly property real signedCurrent: status === "Discharging" ? -current : (status === "Charging" ? current : 0)
    readonly property real powerW: voltage * signedCurrent
    readonly property bool limitActive: profile === "stationary"
    readonly property real health: chargeFullDesign > 0 ? 100 * chargeFull / chargeFullDesign : -1
    readonly property string stateText: {
        if (status === "Charging") return i18n("Charging");
        if (status === "Discharging") return i18n("Discharging");
        if (acOnline) return limitActive ? i18n("Plugged in – charging paused (limit active)") : i18n("Plugged in – not charging");
        return i18n("Idle");
    }
    readonly property string iconName: status === "Charging" ? "battery-full-charging-symbolic"
        : (status === "Discharging" ? "battery-full-symbolic" : "battery-full-charged-symbolic")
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
                root.acOnline = m.ac === "1";
                root.profile = m.profile || "";
                root.chargeFull = parseFloat(m.charge_full || "0");
                root.chargeFullDesign = parseFloat(m.charge_full_design || "0");
                root.ready = true;
                root.recordSample();
            }
            disconnectSource(source);
        }
    }

    function maxLines() { return Math.ceil(keepSec / Math.max(1, Plasmoid.configuration.interval)) + 100; }

    function recordSample() {
        var t = Math.floor(Date.now() / 1000);
        var sample = { t: t, v: voltage, i: signedCurrent };
        var h = history.slice();
        h.push(sample);
        var cutoff = t - keepSec;
        while (h.length && h[0].t < cutoff) h.shift();
        history = h;
        sampleCount++;
        var cmd = "mkdir -p " + histDir + " && echo '" + t + "," + voltage.toFixed(3) + "," + signedCurrent.toFixed(3) + "' >> " + histFile;
        // prune the file now and then so it does not grow forever
        if (sampleCount % 500 === 0)
            cmd += " && tail -n " + maxLines() + " " + histFile + " > " + histFile + ".tmp && mv " + histFile + ".tmp " + histFile;
        store.connectSource(cmd);
    }

    Plasma5Support.DataSource {
        id: store
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            if (source.indexOf("# load") === 0) {
                var lines = (data["stdout"] || "").split("\n"), loaded = [];
                var cutoff = Date.now() / 1000 - root.keepSec;
                lines.forEach(l => {
                    var f = l.split(",");
                    if (f.length === 3) {
                        var t = parseInt(f[0]), v = parseFloat(f[1]), i = parseFloat(f[2]);
                        if (t > cutoff && v > 0) loaded.push({ t: t, v: v, i: i });
                    }
                });
                // keep samples recorded before the load finished
                root.history = loaded.concat(root.history.filter(p => loaded.length === 0 || p.t > loaded[loaded.length - 1].t));
            }
            disconnectSource(source);
        }
    }

    Component.onCompleted: store.connectSource("# load\ntail -n " + maxLines() + " " + histFile + " 2>/dev/null")

    function poll() {
        var d = "/sys/class/power_supply/" + Plasmoid.configuration.battery.replace(/[^A-Za-z0-9_.-]/g, "");
        exec.connectSource("for f in voltage_now current_now status capacity charge_full charge_full_design; do echo \"$f=$(cat " + d + "/$f 2>/dev/null)\"; done; "
            + "echo \"ac=$(cat /sys/class/power_supply/A*/online 2>/dev/null | head -1)\"; "
            + "echo \"profile=$(cat /sys/devices/platform/tuxedo_keyboard/charging_profile/charging_profile 2>/dev/null)\"" );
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
                source: root.iconName
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
            }
            PlasmaComponents.Label { text: root.label }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 22
        Layout.minimumHeight: Kirigami.Units.gridUnit * 22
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
        PlasmaComponents.Label {
            Layout.alignment: Qt.AlignHCenter
            text: root.stateText
            font.bold: true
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
            PlasmaComponents.Label { text: (root.signedCurrent > 0 ? "+" : "") + root.signedCurrent.toFixed(2) + " A" }
            PlasmaComponents.Label { text: i18n("Power") }
            PlasmaComponents.Label { text: (root.powerW > 0 ? "+" : "") + root.powerW.toFixed(1) + " W" }
            PlasmaComponents.Label { text: i18n("AC adapter") }
            PlasmaComponents.Label { text: root.acOnline ? i18n("connected") : i18n("not connected") }
            PlasmaComponents.Label { text: i18n("Charge limit profile") }
            PlasmaComponents.Label { text: root.profile === "" ? i18n("n/a") : root.profile + (root.limitActive ? i18n(" (80% limit)") : "") }
            PlasmaComponents.Label { text: i18n("Capacity vs. design") }
            PlasmaComponents.Label { text: root.health >= 0 ? root.health.toFixed(1) + " %" : i18n("n/a") }
        }
        RowLayout {
            Layout.fillWidth: true
            PlasmaComponents.ComboBox {
                id: modeBox
                Layout.fillWidth: true
                model: [i18n("Cell voltage"), i18n("Charge (estimate)"), i18n("Power")]
                currentIndex: ["cell", "percent", "power"].indexOf(root.graphMode)
                onActivated: root.graphMode = ["cell", "percent", "power"][currentIndex]
            }
            PlasmaComponents.ComboBox {
                id: windowBox
                model: [i18n("1 h"), i18n("6 h"), i18n("24 h")]
                currentIndex: [3600, 21600, 86400].indexOf(root.graphWindow)
                onActivated: root.graphWindow = [3600, 21600, 86400][currentIndex]
            }
        }
        HistoryGraph {
            id: graph
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 8
            points: root.history
            cells: root.cells
            mode: root.graphMode
            windowSec: root.graphWindow
            maxGapSec: Math.max(600, 3 * Plasmoid.configuration.interval)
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
