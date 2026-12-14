#!/bin/sh
cd "$(dirname "$0")" || exit 1
kpackagetool6 -t Plasma/Applet --upgrade package 2>/dev/null || kpackagetool6 -t Plasma/Applet --install package
