.pragma library

// Resting open-circuit voltage per cell -> state of charge (%).
// These are APPROXIMATIONS; real packs differ. Tune the points if needed.
var curves = {
    // standard Li-ion, 4.2 V full
    "liion": [
        [3.00, 0], [3.30, 4], [3.50, 12], [3.60, 20], [3.70, 35], [3.80, 50],
        [3.90, 63], [4.00, 77], [4.10, 89], [4.20, 100]
    ],
    // high-voltage Li-ion (LiHV), 4.35 V full
    "lihv": [
        [3.00, 0], [3.30, 3], [3.45, 8], [3.60, 18], [3.70, 30], [3.78, 42],
        [3.85, 52], [3.93, 62], [4.00, 68], [4.10, 75], [4.158, 80],
        [4.25, 90], [4.35, 100]
    ]
};

var chemNames = {
    "liion": "Li-ion (4.2 V/cell)",
    "lihv": "LiHV (4.35 V/cell)"
};

function percent(cellVolt, chem) {
    var c = curves[chem] || curves["lihv"];
    if (cellVolt <= c[0][0]) return 0;
    var last = c[c.length - 1];
    if (cellVolt >= last[0]) return 100;
    for (var i = 1; i < c.length; i++) {
        if (cellVolt <= c[i][0]) {
            var a = c[i - 1], b = c[i];
            return a[1] + (b[1] - a[1]) * (cellVolt - a[0]) / (b[0] - a[0]);
        }
    }
    return 100;
}

// Best guess of the pack layout from what sysfs reports (volts; 0 = unknown).
// Returns { cells, chem, reason }.
function detect(vmin, vmax, vnow) {
    if (!(vnow > 0)) return { cells: 1, chem: "liion", reason: "no voltage reading yet" };
    var best = 0, bestScore = Infinity;
    for (var c = 1; c <= 8; c++) {
        var pv = vnow / c;
        if (pv < 3.0 || pv > 4.4) continue;
        if (vmin > 0 && (vmin / c < 2.4 || vmin / c > 4.0)) continue;
        if (vmax > 0 && (vmax / c < 4.1 || vmax / c > 4.4)) continue;
        var score = vmin > 0 ? Math.abs(vmin / c - 3.7) : Math.abs(pv - 3.85);
        if (score < bestScore) { bestScore = score; best = c; }
    }
    if (best === 0) best = Math.max(1, Math.round(vnow / 3.85));

    var chem, why;
    if (vmax > 0 && vmax / best >= 4.3) { chem = "lihv"; why = "max design voltage " + vmax.toFixed(1) + " V"; }
    else if (vmax > 0) { chem = "liion"; why = "max design voltage " + vmax.toFixed(1) + " V"; }
    else if (vmin > 0 && vmin / best >= 3.8) { chem = "lihv"; why = "design voltage " + vmin.toFixed(1) + " V = " + (vmin / best).toFixed(2) + " V/cell"; }
    else if (vnow / best > 4.25) { chem = "lihv"; why = "current voltage " + (vnow / best).toFixed(2) + " V/cell is above 4.2 V"; }
    else { chem = "liion"; why = vmin > 0 ? "design voltage " + vmin.toFixed(1) + " V" : "no design voltage reported, assuming standard cells"; }
    return { cells: best, chem: chem, reason: why };
}
