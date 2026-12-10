.pragma library

// Battery of the connected Bluetooth devices for the bar (BluetoothService).
// Some devices report a placeholder level on connect (Xbox controllers send
// 50%, then the real level ~4 s later), so the service passes only levels
// that have settled.
//
//   levels  [percent, ...]: settled levels of the connected devices, 0-100
//
// Returns { percentage, tone, alert } for the lowest level, percentage -1
// when no device reports one

function summary(levels) {
    if (levels.length === 0)
        return {
            percentage: -1,
            tone: "normal",
            alert: false
        };
    const p = Math.min(...levels);
    return {
        percentage: p,
        tone: p < 10 ? "error" : p < 20 ? "warning" : "normal",
        alert: p < 20
    };
}
