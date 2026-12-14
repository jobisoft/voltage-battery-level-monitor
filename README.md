# voltage-battery-level.monitor

KDE Plasma 6 widget (Miniprogramm) that estimates the **real** battery charge from
the cell voltage (`/sys/class/power_supply/BAT0/voltage_now`).

Useful on laptops (e.g. TUXEDO) whose firmware caps charging at 80 % but still
reports 100 % to the OS.

## Install

```sh
./install.sh        # kpackagetool6 --install/--upgrade
```
Then right-click the panel → *Add Widgets…* → "Voltage Battery Level".

## Notes
- Voltage → % uses an approximate 4.35 V LiHV resting curve in
  `package/contents/ui/curve.js`. Tune it to your pack.
- Only accurate when the battery is at rest (current ≈ 0). While charging or
  discharging the value is shown with `~`.
- Settings: battery device, number of cells in series (default 4), update interval.
