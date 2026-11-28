#!/bin/bash
# ORIZON: fix-menus — puts ONLY the context menus right, without running the whole installer (which can take long):
#   1. copies the start menus (Win 10 / Win 11 / compact) and the other widgets into Plasma,
#   2. builds and installs the "orizon" menu style and switches it on for everything,
#   3. restarts the Plasma shell with the QML cache dropped, and shows the QML errors of the ORIZON widgets, if any.
#   sudo bash fix-menus.sh        (from the folder of the archive)
if [[ $EUID -ne 0 ]]; then
    if command -v sudo >/dev/null 2>&1; then exec sudo bash "$0" "$@"; fi
    exec su -c "bash $(printf '%q ' "$0" "$@")"
fi
export PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin" DEBIAN_FRONTEND=noninteractive
G='\033[0;32m'; R='\033[0;31m'; Y='\033[1;33m'; C='\033[0;36m'; N='\033[0m'
step() { echo -e "\n${C}[ORIZON]${N} $1"; }
ok()   { echo -e "${G}  ✓ $1${N}"; }
warn() { echo -e "${Y}  ⚠ $1${N}"; }
err()  { echo -e "${R}  ✗ $1${N}"; }

QUICK=0; [ "${1:-}" = "--quick" ] && QUICK=1          # --quick: only the widgets and the Plasma restart (used first by update-kde.sh)
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -d "$DIR/plasmoids/com.orizon.startmenu" ] || { err "run it from the folder of the ORIZON archive (plasmoids/ not found)"; exit 1; }

REAL_USER="${ORIZON_USER:-${SUDO_USER:-}}"
[ -z "$REAL_USER" ] || [ "$REAL_USER" = root ] && REAL_USER="$(logname 2>/dev/null || true)"
if [ -z "$REAL_USER" ] || [ "$REAL_USER" = root ]; then
    REAL_USER="$(getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ { print $1; exit }')"
fi
USER_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
echo "User: $REAL_USER"

# ── 1. the widgets ──
step "Installing the widgets (start menus and the others)..."
mkdir -p /usr/share/plasma/plasmoids
for w in "$DIR"/plasmoids/com.orizon.*; do
    n="$(basename "$w")"
    rm -rf "/usr/share/plasma/plasmoids/$n"
    cp -r "$w" "/usr/share/plasma/plasmoids/$n"
done
for f in startmenu startmenu11 startmenu11mini; do
    [ -f "/usr/share/plasma/plasmoids/com.orizon.$f/contents/ui/CtxMenu.qml" ] && ok "com.orizon.$f has the new context menu" || err "com.orizon.$f: CtxMenu.qml is missing"
done
# the theme script: `orizon --theme dark|light|twilight` (the themes are the stock Breeze ones + ORIZON)
mkdir -p /opt/orizon/scripts /opt/orizon/kde
install -m 755 "$DIR/scripts/apply-kde-theme.sh" /opt/orizon/scripts/apply-kde-theme.sh
install -m 755 "$DIR/scripts/orizon-theme.sh" /opt/orizon/scripts/orizon-theme.sh
install -m 755 "$DIR/scripts/orizon-app-icons.sh" /opt/orizon/scripts/orizon-app-icons.sh
ln -sf /opt/orizon/scripts/orizon-theme.sh /usr/local/bin/orizon-theme
ln -sf /opt/orizon/scripts/orizon-app-icons.sh /usr/local/bin/orizon-app-icons
# the watcher of an older version (it could start a second theme application on top of the first): replaced by the new one
pkill -u "$REAL_USER" -f orizon-theme-watcher.sh 2>/dev/null || true
install -m 755 "$DIR/scripts/orizon-theme-watcher.sh" /opt/orizon/scripts/orizon-theme-watcher.sh 2>/dev/null || true
rm -rf /opt/orizon/kde && mkdir -p /opt/orizon/kde
rm -rf /opt/orizon/kde/breeze-overlay && cp -r "$DIR/kde/breeze-overlay" /opt/orizon/kde/breeze-overlay
install -m 755 "$DIR/scripts/orizon-breeze-themes.sh" /opt/orizon/scripts/orizon-breeze-themes.sh
install -m 755 "$DIR/scripts/orizon-edit-toolbar.sh" /opt/orizon/scripts/orizon-edit-toolbar.sh
install -m 755 "$DIR/scripts/orizon-add-panel.sh" /opt/orizon/scripts/orizon-add-panel.sh
ln -sf /opt/orizon/scripts/orizon-breeze-themes.sh /usr/local/bin/orizon-breeze-themes
bash "$DIR/scripts/orizon-breeze-themes.sh" || warn "orizon-breeze-themes reported an error"
cp "$DIR/kde/plasma-appletsrc-default" /opt/orizon/kde/ 2>/dev/null || true
install -m 755 "$DIR/scripts/orizon-restart-plasma.sh" /opt/orizon/scripts/orizon-restart-plasma.sh
ln -sf /opt/orizon/scripts/orizon-restart-plasma.sh /usr/local/bin/orizon-restart-plasma
install -m 755 "$DIR/scripts/orizon-diag.sh" /usr/local/bin/orizon-diag
for t in ORIZON-Dark ORIZON-Light; do [ -d "$DIR/kde/icons/$t" ] && { rm -rf "/usr/share/icons/$t"; cp -r "$DIR/kde/icons/$t" "/usr/share/icons/$t"; gtk-update-icon-cache -q -f "/usr/share/icons/$t" 2>/dev/null || true; }; done
ok "theme script, Breeze-based themes and icon themes updated"
# start the new watcher in the session of the user (if there is one)
if [ -S "/run/user/$(id -u "$REAL_USER")/bus" ]; then
    sudo -u "$REAL_USER" env XDG_RUNTIME_DIR="/run/user/$(id -u "$REAL_USER")" DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u "$REAL_USER")/bus" \
        setsid nohup bash /opt/orizon/scripts/orizon-theme-watcher.sh >/dev/null 2>&1 < /dev/null &
fi
# the helper scripts that the widgets call
install -m 755 "$DIR/scripts/orizon-menu-style.sh" /usr/local/bin/orizon-menu-style 2>/dev/null || true

# ── 2. the style of all the system menus ──
if [ "$QUICK" = 0 ]; then
    step "ORIZON menu style (rounded menus of Dolphin, the desktop, the panel...)"
    rm -rf /opt/orizon/orizon-style && mkdir -p /opt/orizon && cp -r "$DIR/tools/orizon-style" /opt/orizon/orizon-style
    ORIZON_STYLE_SRC=/opt/orizon/orizon-style SUDO_USER="$REAL_USER" bash "$DIR/scripts/orizon-menu-style.sh" || warn "the style could not be set up (see above)"
fi

# ── 3. the Plasma shell ──
step "Restarting the Plasma shell (the QML cache is dropped)..."
UID_N="$(id -u "$REAL_USER")"; RT="/run/user/$UID_N"
if [ -S "$RT/bus" ]; then
    ENVV=(XDG_RUNTIME_DIR="$RT" DBUS_SESSION_BUS_ADDRESS="unix:path=$RT/bus")
    WL="$(cd "$RT" 2>/dev/null && ls -1 wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)"
    if [ -n "$WL" ]; then ENVV+=(WAYLAND_DISPLAY="$WL" XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland); else ENVV+=(XDG_SESSION_TYPE=x11); fi
    XS="$(ls -1 /tmp/.X11-unix 2>/dev/null | grep -E '^X[0-9]+$' | head -1)"; [ -n "$XS" ] && ENVV+=(DISPLAY=":${XS#X}")
    AS=(sudo -u "$REAL_USER" env "${ENVV[@]}")
    "${AS[@]}" kbuildsycoca5 --noincremental >/dev/null 2>&1 || true
    "${AS[@]}" kquitapp5 plasmashell >/dev/null 2>&1 || true
    sleep 2
    rm -rf "$USER_HOME/.cache/plasmashell/qmlcache" "$USER_HOME/.cache/plasma-svgelements-"* 2>/dev/null
    LOG=/tmp/orizon-plasmashell.log; : > "$LOG"; chmod 666 "$LOG"
    # with the style in this session, so that even the first start already has the new menus
    STY=""; [ -f /etc/xdg/plasma-workspace/env/orizon-style.sh ] && STY="QT_STYLE_OVERRIDE=orizon"
    "${AS[@]}" env $STY nohup plasmashell >"$LOG" 2>&1 &
    disown
    sleep 12
    ok "Plasma shell restarted"
    echo; echo "QML errors of the ORIZON widgets (nothing below = none):"
    grep -iE "orizon|CtxMenu|CtxPanel|Core\.qml|main\.qml.*(error|Error)|TypeError|ReferenceError" "$LOG" | grep -viE "deprecated|Injection of parameters" | head -25
else
    warn "no running Plasma session found for $REAL_USER: log out and log in again"
fi

if [ "$QUICK" = 1 ]; then exit 0; fi
echo; step "Check"
bash /usr/local/bin/orizon-menu-style --status 2>/dev/null || true
echo
echo -e "${G}Done.${N} Themes: run  orizon --theme dark  (or light / twilight) in a NEW terminal.\nTest: right-click an app in the start menu. For the menus of Dolphin and the other programs: LOG OUT AND LOG IN once."
echo "If something is still wrong, send the text of this window."
