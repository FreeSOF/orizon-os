#!/bin/bash
# orizon-diag — collects what is needed to find out why the desktop does not come back (black screen after a theme change,
# menus that stay plain ...). Writes ~/orizon-diag.txt and prints it. Works from a text console too (Ctrl+Alt+F3).
#   orizon-diag            then send the text of ~/orizon-diag.txt
if [ "$EUID" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then exec runuser -u "$SUDO_USER" -- "$0" "$@"; fi
OUT="$HOME/orizon-diag.txt"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
[ -S "$XDG_RUNTIME_DIR/bus" ] && export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
sec() { printf '\n===== %s =====\n' "$1"; }
{
    echo "ORIZON diagnostics  $(date '+%F %T')  user: $(id -un)"
    sec "system"
    grep -E '^(PRETTY_NAME|VERSION_ID|ID)=' /etc/os-release; uname -r
    echo "virtualization: $(systemd-detect-virt 2>/dev/null)"
    lspci 2>/dev/null | grep -iE 'vga|3d|display' | head -3
    sec "versions"
    plasmashell --version 2>/dev/null; kwin_wayland --version 2>/dev/null; kwin_x11 --version 2>/dev/null
    qmake -query QT_VERSION 2>/dev/null; dpkg -l 2>/dev/null | awk '/qt5-style-kvantum|plasma-workspace |kde-cli-tools|qdbus/ {print $2, $3}'
    sec "session"
    echo "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-?}  WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-?}  DISPLAY=${DISPLAY:-?}  QT_STYLE_OVERRIDE=${QT_STYLE_OVERRIDE:-?}"
    loginctl list-sessions --no-legend 2>/dev/null
    echo "-- running:"; pgrep -a -u "$(id -u)" -x plasmashell; pgrep -a -u "$(id -u)" -f 'kwin_(wayland|x11)'; pgrep -a -u "$(id -u)" -x sddm-greeter
    echo "-- plasmashell answers on D-Bus: $( (qdbus org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 || qdbus-qt5 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1) && echo yes || echo NO)"
    sec "settings"
    for k in "KDE widgetStyle" "KDE LookAndFeelPackage" "General ColorScheme" "Icons Theme"; do set -- $k; echo "kdeglobals [$1] $2 = $(kreadconfig5 --file kdeglobals --group "$1" --key "$2" 2>/dev/null)"; done
    echo "plasmarc [Theme] name = $(kreadconfig5 --file plasmarc --group Theme --key name 2>/dev/null)"
    echo "global theme: $(kreadconfig5 --file kdeglobals --group KDE --key LookAndFeelPackage 2>/dev/null)  widget style: $(kreadconfig5 --file kdeglobals --group KDE --key widgetStyle 2>/dev/null)"
    ls -la "$HOME/.config"/plasma-org.kde.plasma.desktop-appletsrc* 2>/dev/null
    find /usr/lib -name liborizonstyle.so 2>/dev/null
    sec "orizon-theme-apply.log (last 70)"
    tail -n 70 "$HOME/.config/orizon-theme-apply.log" 2>/dev/null
    sec "orizon-plasmashell.log (last 50)"
    tail -n 50 "$HOME/.cache/orizon-plasmashell.log" 2>/dev/null
    sec "launch.log (applications started from the menu; last 25)"
    tail -n 25 "$HOME/.cache/orizon/launch.log" 2>/dev/null
    sec "journal (this boot): plasma, kwin, crashes"
    journalctl --user -b --no-pager 2>/dev/null | grep -iE 'plasmashell|kwin|segfault|coredump|crash|abort|orizon|QML|TypeError' | tail -n 70
    sec "core dumps"
    coredumpctl list --no-pager 2>/dev/null | tail -n 8
    sec "kernel (graphics)"
    (dmesg 2>/dev/null || journalctl -k -b --no-pager 2>/dev/null) | grep -iE 'drm|gpu|virtio|i915|amdgpu|nouveau|vmwgfx|segfault' | tail -n 15
} > "$OUT" 2>&1
cat "$OUT"
echo; echo "Saved: $OUT  — send its text."
