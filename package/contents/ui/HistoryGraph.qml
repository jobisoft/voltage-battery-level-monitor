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
        if (mode === "power") return Math.abs(p.v * p.i);   // magnitude, so 0 can stay at the bottom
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
        var pts = [], lo = 0, hi = 0, hiData = 0;
        for (var x = 0; x < w; x++) {
            if (!cnt[x]) continue;
            var y = sum[x] / cnt[x];
            pts.push({ x: x, y: y });
            hiData = Math.max(hiData, y);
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

        // Fixed scale with 0 at the bottom (power: top rounded up to a "nice" value)
        lo = 0;
        if (mode === "percent") hi = 100;
        else if (mode === "cell") hi = 4.5;
        else {
            var steps = [5, 10, 20, 30, 50, 75, 100, 150, 200, 300];
            hi = steps[steps.length - 1];
            for (var q = 0; q < steps.length; q++) if (steps[q] >= hiData) { hi = steps[q]; break; }
        }
        // light grid + labels at 0, 50 %, 100 % of the scale
        for (var gi = 0; gi <= 2; gi++) {
            var gv = hi * gi / 2, gy = padT + h - gi / 2 * h;
            if (gi > 0 && gi < 2) {
                ctx.strokeStyle = Qt.rgba(text.r, text.g, text.b, 0.12);
                ctx.beginPath(); ctx.moveTo(padL, gy); ctx.lineTo(padL + w, gy); ctx.stroke();
            }
            ctx.fillStyle = text;
            ctx.fillText(fmt(gv), 2, gi === 2 ? gy + 9 : (gi === 0 ? gy : gy + 4));
        }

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
