#!/bin/bash
# orizon-diag-size — prints everything that decides the SIZE of the ORIZON widgets and menus.
# Run it inside the graphical session (a terminal in Plasma) and send the output if the menus look too big:
#     orizon-diag-size
# The ORIZON menus are sized in "grid units" (gridUnit = the height of one line of the interface font), so the font,
# the DPI and the scale of the screen are what matters.
echo "== session"
echo "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-?}  WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-}  DISPLAY=${DISPLAY:-}"
echo "QT_SCALE_FACTOR=${QT_SCALE_FACTOR:-}  QT_AUTO_SCREEN_SCALE_FACTOR=${QT_AUTO_SCREEN_SCALE_FACTOR:-}  QT_FONT_DPI=${QT_FONT_DPI:-}  GDK_SCALE=${GDK_SCALE:-}"
echo "== fonts (kdeglobals)"
for k in font menuFont toolBarFont smallestReadableFont; do echo "$k = $(kreadconfig5 --file kdeglobals --group General --key $k 2>/dev/null)"; done
echo "forceFontDPI = $(kreadconfig5 --file kcmfonts --group General --key forceFontDPI 2>/dev/null)   forceFontDPIWayland = $(kreadconfig5 --file kcmfonts --group General --key forceFontDPIWayland 2>/dev/null)"
echo "fc-match sans: $(fc-match sans 2>/dev/null)    fc-match Ubuntu: $(fc-match Ubuntu 2>/dev/null)"
echo "== screens"
command -v kscreen-doctor >/dev/null 2>&1 && kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^Output:|Geometry:|Scale:' | head -12
command -v xdpyinfo >/dev/null 2>&1 && xdpyinfo 2>/dev/null | grep -E 'dimensions|resolution'
echo "== what Qt/Plasma use"
QML="$(mktemp /tmp/orizon-diag-XXXX.qml)"
cat > "$QML" << 'EOF'
import QtQuick 2.15
import QtQuick.Window 2.15
import org.kde.plasma.core 2.0 as PlasmaCore
Window {
    visible: true; width: 10; height: 10
    Component.onCompleted: {
        console.log("gridUnit=" + PlasmaCore.Units.gridUnit + "  devicePixelRatio=" + Screen.devicePixelRatio
                    + "  logicalDPI=" + Math.round(Screen.logicalPixelDensity * 25.4) + "  screen=" + Screen.width + "x" + Screen.height)
        console.log("default font: " + PlasmaCore.Theme.defaultFont.family + " " + PlasmaCore.Theme.defaultFont.pointSize + "pt")
        Qt.quit()
    }
}
EOF
if command -v qmlscene >/dev/null 2>&1; then timeout 10 qmlscene "$QML" 2>&1 | grep -E 'gridUnit|default font'
else echo "(qmlscene is not installed: apt install qtdeclarative5-dev-tools — then run this again for the grid unit)"; fi
rm -f "$QML"
echo
echo "A normal Plasma at 96 dpi has gridUnit=18. The ORIZON compact menu is 35 x 43 grid units, the classic one 40 x 38."
