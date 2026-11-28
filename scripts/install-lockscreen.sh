#!/bin/bash
# ORIZON: put the lock screen, the taskbar layout and the defaults from THIS archive into the three ORIZON global
# themes (Orizon Light/Dark/Twilight, built from Breeze) of the running system (no full reinstall).
#
# Usage:  bash scripts/install-lockscreen.sh
set -e
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
[ -f "$HERE/kde/breeze-overlay/lockscreen/LockScreenUi.qml" ] || { echo "Not found: $HERE/kde/breeze-overlay/lockscreen/LockScreenUi.qml" >&2; exit 1; }
sudo bash "$HERE/scripts/orizon-breeze-themes.sh"
LAF="$(kreadconfig5 --file kdeglobals --group KDE --key LookAndFeelPackage 2>/dev/null)"
echo "Installed. Current global theme: ${LAF:-<none>}"
echo "Preview (no real lock):  kscreenlocker_greet --testing --theme ${LAF:-com.orizon.orizon-light}"
echo "Real test:               Meta+L"
