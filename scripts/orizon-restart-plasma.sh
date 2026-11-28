#!/bin/bash
# orizon-restart-plasma — restarts the Plasma shell (desktop, panels) and makes SURE it is up again.
#   orizon-restart-plasma              quits it, clears the caches, starts it, checks it
#   orizon-restart-plasma --start-only just starts it (when it is not running) and checks it
#   orizon-restart-plasma --stop-only  quits it for sure (kquitapp5, then SIGTERM, then SIGKILL) and clears the caches
# If the screen is black after a theme change (the shell did not come back): press Ctrl+Alt+F3, log in, run this command,
# then Ctrl+Alt+F1 / F2 to return. It also works from a terminal inside the session.
# If the shell dies again right after the start, the panel configuration is the suspect: it is saved as
# *.broken-<date> and the default ORIZON panel is put back (one more try), so the desktop always comes back.
START_ONLY=0; STOP_ONLY=0
[ "${1:-}" = "--start-only" ] && START_ONLY=1
[ "${1:-}" = "--stop-only" ] && STOP_ONLY=1
G='\033[0;32m'; R='\033[0;31m'; Y='\033[1;33m'; N='\033[0m'
if [ "$EUID" -eq 0 ] && [ -n "${SUDO_USER:-}" ]; then exec runuser -u "$SUDO_USER" -- "$0" "$@"; fi
UID_N="$(id -u)"; RT="/run/user/$UID_N"; LOG="$HOME/.cache/orizon-plasmashell.log"
mkdir -p "$HOME/.cache"

# the session environment (a terminal on tty3 has none of it)
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$RT}"
[ -S "$XDG_RUNTIME_DIR/bus" ] && export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    W="$(cd "$XDG_RUNTIME_DIR" 2>/dev/null && ls -1 wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)"
    [ -n "$W" ] && export WAYLAND_DISPLAY="$W"
fi
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    export XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland
else
    export XDG_SESSION_TYPE=x11
    X="$(ls -1 /tmp/.X11-unix 2>/dev/null | grep -E '^X[0-9]+$' | head -1)"; [ -n "$X" ] && export DISPLAY="${DISPLAY:-:${X#X}}"
fi
[ -f /etc/xdg/plasma-workspace/env/orizon-style.sh ] && . /etc/xdg/plasma-workspace/env/orizon-style.sh

# The session environment as the REAL session has it (XDG_CURRENT_DESKTOP, QT_QPA_PLATFORMTHEME, XAUTHORITY, DESKTOP_SESSION ...):
# taken from the running shell (or from KWin) before it is stopped. A shell started with a thinner environment than the
# session's own behaves differently (and every program it launches inherits that).
SESSION_ENV_FILE="$(mktemp 2>/dev/null || echo /tmp/orizon-session-env.$UID_N)"
capture_env() {
    local pid
    pid="$(pgrep -u "$UID_N" -x plasmashell 2>/dev/null | head -1)"
    [ -n "$pid" ] || pid="$(pgrep -u "$UID_N" -f 'kwin_(wayland|x11)' 2>/dev/null | head -1)"
    [ -n "$pid" ] || pid="$(pgrep -u "$UID_N" -x kded5 2>/dev/null | head -1)"
    if [ -n "$pid" ] && [ -r "/proc/$pid/environ" ]; then
        tr '\0' '\n' < "/proc/$pid/environ" | grep -E '^[A-Za-z_][A-Za-z0-9_]*=' | grep -vE '^(_|SHLVL|OLDPWD|PWD|SESSION_MANAGER)=' > "$SESSION_ENV_FILE"
    fi
}
capture_env
trap 'rm -f "$SESSION_ENV_FILE"' EXIT

running() { pgrep -u "$UID_N" -x plasmashell >/dev/null 2>&1; }
ready()   { { command -v qdbus >/dev/null 2>&1 && qdbus org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; } || \
            { command -v qdbus-qt5 >/dev/null 2>&1 && qdbus-qt5 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; }; }

stop_shell() {
    kquitapp5 plasmashell >/dev/null 2>&1 || true
    for _ in $(seq 1 20); do running || return 0; sleep 0.5; done
    pkill -u "$UID_N" -x plasmashell 2>/dev/null; sleep 1
    running && pkill -9 -u "$UID_N" -x plasmashell 2>/dev/null
    sleep 1
}

# start it detached from this terminal and from the theme script (no inherited lock: 9>&-), then watch it for ~20 s:
# it has to be running AND answer on D-Bus; a shell that dies in the first seconds is a failed start
start_shell() {
    : >> "$LOG"; echo "--- $(date '+%F %T') start" >> "$LOG"
    if command -v systemctl >/dev/null 2>&1 && systemctl --user is-enabled plasma-plasmashell.service >/dev/null 2>&1; then
        systemctl --user restart plasma-plasmashell.service >>"$LOG" 2>&1 9>&-
    else
        if [ -s "$SESSION_ENV_FILE" ]; then
            mapfile -t _ENV < "$SESSION_ENV_FILE"
            setsid nohup env -i "${_ENV[@]}" plasmashell >>"$LOG" 2>&1 9>&- < /dev/null &
        else
            setsid nohup plasmashell >>"$LOG" 2>&1 9>&- < /dev/null &
        fi
    fi
    local t=0
    while [ $t -lt 40 ]; do
        sleep 0.5; t=$((t + 1))
        if running && ready; then sleep 4; running && ready && return 0; return 1; fi
    done
    return 1
}

reset_panel() {
    local cfg="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" def=""
    for d in /opt/orizon/kde/plasma-appletsrc-default /etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc; do [ -f "$d" ] && { def="$d"; break; }; done
    [ -n "$def" ] || return 1
    [ -f "$cfg" ] && mv -f "$cfg" "$cfg.broken-$(date +%Y%m%d-%H%M%S)"
    cp "$def" "$cfg"
    echo -e "${Y}  the panel configuration was reset to the ORIZON default (the old one is saved next to it as .broken-…)${N}"
}

# The caches that keep an OLD theme alive: the QML and SVG caches of the shell, the Plasma theme cache and the ICON cache
# (with a stale icon cache the new "dark" icon set kept the light icons and everything blended into the background).
clear_caches() {
    rm -rf "$HOME/.cache/plasmashell/qmlcache" "$HOME/.cache/plasma-svgelements-"* "$HOME/.cache/plasma_theme_"*.kcache \
           "$HOME/.cache/icon-cache.kcache" "$HOME/.cache/kioexec" 2>/dev/null
    rm -f "$HOME/.cache/ksycoca5_"* 2>/dev/null
    kbuildsycoca5 --noincremental >/dev/null 2>&1 || true
}

if [ "$START_ONLY" = 0 ]; then
    echo "Stopping the Plasma shell..."; stop_shell
    if running; then echo -e "${R}The Plasma shell could not be stopped.${N}"; exit 1; fi
    clear_caches
    [ "$STOP_ONLY" = 1 ] && { echo -e "${G}Stopped, caches cleared.${N}"; exit 0; }
fi
if running && ready; then echo -e "${G}The Plasma shell is running.${N}"; exit 0; fi
running && stop_shell

echo "Starting the Plasma shell..."
if start_shell; then echo -e "${G}Plasma is up.${N}"; exit 0; fi
echo -e "${Y}The shell did not stay up. Second try...${N}"; stop_shell
if start_shell; then echo -e "${G}Plasma is up.${N}"; exit 0; fi
echo -e "${Y}Still not: resetting the panel configuration...${N}"; stop_shell
reset_panel && rm -rf "$HOME/.cache/plasmashell/qmlcache"
if start_shell; then echo -e "${G}Plasma is up (with the default ORIZON panel).${N}"; exit 0; fi
echo -e "${R}The Plasma shell does not start. The last lines of its log ($LOG):${N}"
tail -n 25 "$LOG" 2>/dev/null
exit 1
