import QtQuick
import org.kde.kirigami as Kirigami
import "curve.js" as Curve

// Line graph of the recorded history. `points` = [{t (s), v (pack V), i (signed A)}]
Canvas {
    id: g
    property var points: []
    property int cells: 4
    property string chem: "lihv"
    property int windowSec: 86400
    property string mode: "cell"      // cell | percent | power
    property int maxGapSec: 600
    property int tick: 0              // bump to force a repaint

    onPointsChanged: requestPaint()
    onCellsChanged: requestPaint()
    onChemChanged: requestPaint()
    onWindowSecChanged: requestPaint()
    onModeChanged: requestPaint()
    onTickChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function value(p) {
        if (mode === "power") return p.v * p.i;
        var cv = p.v / Math.max(1, cells);
        return mode === "percent" ? Curve.percent(cv, chem) : cv;
    }
    function fmt(y) {
        if (mode === "power") return y.toFixed(1) + " W";
        if (mode === "percent") return Math.round(y) + " %";
        return y.toFixed(3) + " V";
    }
    function windowLabel() {
        return windowSec >= 3600 ? "-" + Math.round(windowSec / 3600) + " h" : "-" + Math.round(windowSec / 60) + " min";
    }

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        var padL = 52, padB = 16, padT = 4, padR = 4;
        var w = width - padL - padR, h = height - padB - padT;
        if (w < 10 || h < 10) return;

        var now = Date.now() / 1000, t0 = now - windowSec;
        // bucket to roughly one value per pixel column (average)
        var sum = new Array(w).fill(0), cnt = new Array(w).fill(0);
        for (var k = 0; k < points.length; k++) {
            var p = points[k];
            if (p.t < t0) continue;
            var b = Math.min(w - 1, Math.floor((p.t - t0) / windowSec * w));
            sum[b] += value(p); cnt[b]++;
        }
        var pts = [], lo = Infinity, hi = -Infinity;
        for (var x = 0; x < w; x++) {
            if (!cnt[x]) continue;
            var y = sum[x] / cnt[x];
            pts.push({ x: x, y: y });
            lo = Math.min(lo, y); hi = Math.max(hi, y);
        }
        var text = Kirigami.Theme.textColor, line = Kirigami.Theme.highlightColor;
        ctx.font = "10px sans-serif";
        ctx.fillStyle = text;
        ctx.strokeStyle = Qt.rgba(text.r, text.g, text.b, 0.25);
        ctx.lineWidth = 1;
        ctx.strokeRect(padL + 0.5, padT + 0.5, w, h);
        ctx.fillText(windowLabel(), padL, height - 3);
        ctx.fillText(i18n("now"), padL + w - 18, height - 3);
        if (pts.length === 0) { ctx.fillText(i18n("no data yet"), padL + 8, padT + h / 2); return; }

        if (hi - lo < 1e-6) { var d = mode === "cell" ? 0.01 : 1; lo -= d; hi += d; }
        var m = (hi - lo) * 0.08; lo -= m; hi += m;
        ctx.fillText(fmt(hi), 2, padT + 9);
        ctx.fillText(fmt(lo), 2, padT + h);

        var gapPx = maxGapSec / windowSec * w;
        ctx.strokeStyle = line; ctx.lineWidth = 1.5;
        ctx.beginPath();
        for (var j = 0; j < pts.length; j++) {
            var px = padL + pts[j].x + 0.5, py = padT + h - (pts[j].y - lo) / (hi - lo) * h;
            if (j === 0 || pts[j].x - pts[j - 1].x > gapPx) ctx.moveTo(px, py);
            else ctx.lineTo(px, py);
        }
        ctx.stroke();
        // single isolated points (after gaps) stay visible
        ctx.fillStyle = line;
        for (var n = 0; n < pts.length; n++) {
            var iso = (n === 0 || pts[n].x - pts[n - 1].x > gapPx) && (n === pts.length - 1 || pts[n + 1].x - pts[n].x > gapPx);
            if (iso) ctx.fillRect(padL + pts[n].x - 1, padT + h - (pts[n].y - lo) / (hi - lo) * h - 1, 3, 3);
        }
    }
}
