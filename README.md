# voltage-battery-level-monitor

KDE Plasma 6 widget that shows the **real** battery charge, estimated from the
cell voltage (`/sys/class/power_supply/BAT0/voltage_now`).

Some laptops (e.g. TUXEDO / Uniwill) cap charging at 80 % in the firmware but still
report 100 % to the OS. The voltage gives the actual level away.

Tested on a TUXEDO laptop (Uniwill EC, 4 × LiHV cells) with TUXEDO OS / Plasma 6.

## Features
- **Info tab**: estimated charge, state (charging / discharging / plugged in but paused),
  pack and cell voltage, current, power, AC adapter, TUXEDO charge-limit profile,
  capacity vs. design.
- **Plot tab**: cell voltage, estimated charge or power over 1 h / 6 h / 24 h. The history is
  stored in `~/.local/state/voltage-battery-level-monitor/history.csv` and survives restarts.
- **Options tab**: auto-detects the system battery (choose one if there are several), shows what the widget *guesses* about your pack (number of cells, Li-ion
  4.2 V vs. LiHV 4.35 V) and lets you override it.

## Install
```sh
git clone https://github.com/<you>/voltage-battery-level-monitor
cd voltage-battery-level-monitor
./install.sh
systemctl --user restart plasma-plasmashell.service   # reload Plasma (running programs are not affected)
```
Then right-click the panel → *Edit Panel* → *Add Widgets…* → "Voltage Battery Level".
`install.sh` uses `kpackagetool6` (package `kf6-kpackage` / `kpackage`) and falls back to a symlink.

## Accuracy – please read
- The voltage → % conversion is an **approximation** (generic resting-voltage curves in
  `package/contents/ui/curve.js`). Expect a few percent of error.
- Voltage only reflects charge when the battery is at rest. While charging or discharging
  the value is shown with a `~`.
- The cell count and cell type are detected from `voltage_min_design` / `voltage_max_design`.
  Firmwares report these inconsistently, so check the Options tab.
- The charge-limit line only exists on TUXEDO systems with the `tuxedo_keyboard` driver
  (`/sys/devices/platform/tuxedo_keyboard/charging_profile/charging_profile`); elsewhere it shows "n/a".

## License
[MPL-2.0](LICENSE)
