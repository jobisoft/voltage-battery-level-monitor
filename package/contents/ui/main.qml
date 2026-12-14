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
    property string device: ""      // battery actually in use, e.g. BAT0
    property var batteries: []      // all system batteries found
    property real vMinDesign: 0
    property real vMaxDesign: 0

    // ---- history (persisted as CSV: epoch,packVolt,signedAmp) ----
    readonly property string histDir: "$HOME/.local/state/voltage-battery-level-monitor"
    readonly property string histFile: histDir + "/history.csv"
    readonly property int keepSec: 86400
    property var history: []
    property int sampleCount: 0
    property int graphWindow: 86400
    property string graphMode: "cell"
    property bool ready: false

    readonly property int pollInterval: Plasmoid.configuration.interval
    // what we guess from sysfs vs. what the user configured (0 / "auto" = use the guess)
    readonly property var detected: Curve.detect(vMinDesign, vMaxDesign, voltage)
    readonly property int cells: Plasmoid.configuration.cells > 0 ? Plasmoid.configuration.cells : detected.cells
    readonly property string chem: Plasmoid.configuration.chemistry !== "auto" ? Plasmoid.configuration.chemistry : detected.chem
    readonly property real cellVoltage: cells > 0 ? voltage / cells : 0
    readonly property real realPercent: Curve.percent(cellVoltage, chem)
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
            if (m.bats !== undefined) root.batteries = m.bats ? m.bats.split(",") : [];
            if (m.device !== undefined) root.device = m.device;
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
                root.vMinDesign = parseFloat(m.voltage_min_design || "0") / 1e6;
                root.vMaxDesign = parseFloat(m.voltage_max_design || "0") / 1e6;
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
        // Finds system batteries (type=Battery, not peripherals), uses the configured one
        // if it exists, otherwise the first one, and prints key=value lines.
        var want = Plasmoid.configuration.battery.replace(/[^A-Za-z0-9_.-]/g, "");
        var sh = [
            "P=/sys/class/power_supply; bats=; first=",
            "for d in $P/*; do n=${d##*/}; [ \"$(cat $d/type 2>/dev/null)\" = Battery ] || continue; [ \"$(cat $d/scope 2>/dev/null)\" = Device ] && continue; bats=\"$bats,$n\"; [ -z \"$first\" ] && first=$n; done",
            "dev=$first; case \",$bats,\" in *\",'" + want + "',\"*) dev='" + want + "';; esac",
            "echo \"bats=${bats#,}\"; echo \"device=$dev\"",
            "for f in voltage_now current_now status capacity charge_full charge_full_design voltage_min_design voltage_max_design; do echo \"$f=$(cat $P/$dev/$f 2>/dev/null)\"; done",
            "echo \"ac=$(cat $P/A*/online 2>/dev/null | head -1)\"",
            "echo \"profile=$(cat /sys/devices/platform/tuxedo_keyboard/charging_profile/charging_profile 2>/dev/null)\""
        ].join("\n");
        exec.connectSource(sh);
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

        PlasmaComponents.TabBar {
            id: tabs
            Layout.fillWidth: true
            PlasmaComponents.TabButton { text: i18n("Info"); icon.name: "dialog-information" }
            PlasmaComponents.TabButton { text: i18n("Plot"); icon.name: "office-chart-line" }
            PlasmaComponents.TabButton { text: i18n("Options"); icon.name: "configure" }
        }
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: tabs.currentIndex
            InfoTab { r: root }
            PlotTab { r: root }
            OptionsTab { r: root }
        }
    }
}
