.pragma library

// Resting open-circuit voltage per cell -> state of charge (%) for a
// 4.35 V high-voltage Li-ion (LiHV) cell. This is an APPROXIMATION;
// adjust the points to match your own pack if needed.
var curve = [
    [3.00,   0],
    [3.30,   3],
    [3.45,   8],
    [3.60,  18],
    [3.70,  30],
    [3.78,  42],
    [3.85,  52],
    [3.93,  62],
    [4.00,  68],
    [4.10,  75],
    [4.158, 80],
    [4.25,  90],
    [4.35, 100]
];

function percent(cellVolt) {
    if (cellVolt <= curve[0][0]) return 0;
    var last = curve[curve.length - 1];
    if (cellVolt >= last[0]) return 100;
    for (var i = 1; i < curve.length; i++) {
        if (cellVolt <= curve[i][0]) {
            var a = curve[i - 1], b = curve[i];
            return a[1] + (b[1] - a[1]) * (cellVolt - a[0]) / (b[0] - a[0]);
        }
    }
    return 100;
}
