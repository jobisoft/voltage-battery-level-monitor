#!/bin/sh
# Installs the widget for the current user. Run again to update.
# Uses kpackagetool6 if available, otherwise falls back to a plain symlink.
set -e
cd "$(dirname "$0")"
ID=org.voltagebatterylevel.monitor
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$ID"

if command -v kpackagetool6 >/dev/null 2>&1; then
    kpackagetool6 -t Plasma/Applet --upgrade package 2>/dev/null || kpackagetool6 -t Plasma/Applet --install package
else
    mkdir -p "$(dirname "$DEST")"
    rm -rf "$DEST"
    ln -s "$PWD/package" "$DEST"
    echo "kpackagetool6 not found, symlinked package to $DEST"
fi
echo "Done. Reload Plasma to pick up changes: systemctl --user restart plasma-plasmashell.service"
echo "Then: right-click panel -> Edit Panel -> Add Widgets -> 'Voltage Battery Level'"
