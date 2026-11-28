#!/bin/bash
# ORIZON Updater (KDE-safe)
#
# Updates ORIZON itself to the latest version — pulls the latest repo,
# re-applies branding/theme/config (same steps as install-kde.sh), and
# upgrades system packages — all while running inside a live Plasma
# session, without needing a logout or getting stuck on needrestart
# dialogs / active Plasma processes.
# Not root: sudo if there is one, otherwise ask for the root password (a fresh Debian has no sudo)
if [[ $EUID -ne 0 ]]; then
    if command -v sudo >/dev/null 2>&1; then
        exec sudo "$0" "$@"
    fi
    exec su -c "bash $(printf '%q ' "$0" "$@")"
fi
export PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin"

RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'
YELLOW='\033[1;33m'; NC='\033[0m'; BOLD='\033[1m'

log_step() { echo -e "\n${CYAN}[ORIZON]${NC} ${BOLD}$1${NC}"; }
log_ok()   { echo -e "${GREEN}  ✓ $1${NC}"; }
log_warn() { echo -e "${YELLOW}  ⚠ $1${NC}"; }
log_err()  { echo -e "${RED}  ✗ $1${NC}"; }

echo ""
echo -e "  ${CYAN}${BOLD}╔══════════════════════════════════════╗${NC}"
echo -e "  ${CYAN}${BOLD}║   ORIZON Updater — KDE-safe          ║${NC}"
echo -e "  ${CYAN}${BOLD}╚══════════════════════════════════════╝${NC}"

# ── 0. Locate the ORIZON repo and the real logged-in user ─────────────────
ORIZON_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_SCRIPT="$ORIZON_DIR/install-kde.sh"
[ -f "$INSTALL_SCRIPT" ] || INSTALL_SCRIPT="$ORIZON_DIR/scripts/install-kde.sh"

if [ ! -f "$INSTALL_SCRIPT" ]; then
    log_err "install-kde.sh not found next to this script — cannot re-apply ORIZON."
    log_warn "Run this script from inside your orizon-os clone (e.g. scripts/update-kde.sh)."
    exit 1
fi

# The desktop user: ORIZON_USER, else $SUDO_USER, else the logged-in one, else the first normal account
# (root started from "su -" has none of the first two)
REAL_USER="${ORIZON_USER:-${SUDO_USER:-}}"
[ -z "$REAL_USER" ] || [ "$REAL_USER" = root ] && REAL_USER="$(logname 2>/dev/null || true)"
if [ -z "$REAL_USER" ] || [ "$REAL_USER" = root ]; then
    REAL_USER="$(getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ { print $1; exit }')"
fi
export ORIZON_USER="$REAL_USER"       # install-kde.sh (run below) uses the same user
export ORIZON_UPDATING=1              # an UPDATE: the themes, icons, wallpaper and panel that users have are not touched

# the ORIZON version is ORIZON_VERSION_ID (VERSION_ID is "Beta 4" too)
orizon_version() {
    grep -oP '^ORIZON_VERSION_ID="\K[^"]+' /etc/os-release 2>/dev/null \
        || grep -oP '^VERSION_ID="\K[^"]+' /etc/os-release 2>/dev/null || echo "unknown"
}
CURRENT_VERSION="$(orizon_version)"
log_step "Current version: ${BOLD}${CURRENT_VERSION}${NC}"

# ── 1. Fully non-interactive apt/dpkg — nothing should prompt us ──────────
export DEBIAN_FRONTEND=noninteractive
export UCF_FORCE_CONFFOLD=1
export NEEDRESTART_MODE=a       # 'a' = auto-restart services, no dialog list
export NEEDRESTART_SUSPEND=1    # keep needrestart out of the way during the update
DPKG_OPTS=(-o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

if [ -f /etc/needrestart/needrestart.conf ]; then
    sed -i "s/^#\?\$nrconf{restart}\s*=.*/\$nrconf{restart} = 'a';/" /etc/needrestart/needrestart.conf 2>/dev/null || true
fi

# ── 2. Wait for the dpkg lock instead of failing instantly ────────────────
log_step "Checking dpkg/apt locks..."
WAITED=0
while fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || fuser /var/lib/apt/lists/lock >/dev/null 2>&1; do
    if [ "$WAITED" -eq 0 ]; then
        log_warn "Another process is holding the apt lock (e.g. Discover). Waiting..."
    fi
    sleep 2
    WAITED=$((WAITED + 2))
    if [ "$WAITED" -ge 60 ]; then
        log_warn "Lock held too long — clearing it by force."
        pkill -f plasma-discover 2>/dev/null || true
        systemctl stop packagekit 2>/dev/null || true
        break
    fi
done
log_ok "apt is free"

# ── 3. Pull the latest ORIZON version from the repo ────────────────────────
log_step "Fetching the latest ORIZON version..."
if [ -d "$ORIZON_DIR/.git" ]; then
    # Older clones still point at the previous owner (publuseba) — repoint them.
    OLD_ORIGIN="$(git -C "$ORIZON_DIR" remote get-url origin 2>/dev/null || true)"
    case "$OLD_ORIGIN" in
        *publuseba/orizon-os*)
            git -C "$ORIZON_DIR" remote set-url origin https://github.com/FreeSOF/orizon-os.git
            log_ok "Repo remote moved to github.com/FreeSOF/orizon-os"
            ;;
    esac
    git -C "$ORIZON_DIR" fetch --quiet origin
    git -C "$ORIZON_DIR" reset --quiet --hard origin/main
    log_ok "Repo updated to the latest commit on main"
else
    log_warn "$ORIZON_DIR is not a git checkout — skipping repo update."
    log_warn "Re-clone https://github.com/FreeSOF/orizon-os for automatic version pulls."
fi

# ── 4. System package upgrade (Plasma keeps running as-is) ─────────────────
log_step "Refreshing package lists..."
apt-get update -qq
log_ok "Package lists updated"

log_step "Upgrading system packages..."
# Some postinst scripts (snapd, libfprint, and others that call `systemctl
# restart`/`reload` under the hood via deb-systemd-invoke) can spawn either
# `systemd-tty-ask-password-agent` or `udevadm trigger`/`settle` — and both
# are known to hang forever in a VM (or any session with no console/udev
# queue to actually service them). apt then sits at "Setting up ..."
# indefinitely at 0% CPU, with no way to tell an unattended run apart from
# a package that's just slow.
#
# Run dist-upgrade in the background and watch for exactly those two
# known-hang-prone helper processes. dpkg/apt itself is never touched here —
# only these specific children, and only once each has had a real grace
# period to finish on its own (most of the time they exit in well under a
# second).
UPGRADE_LOG="$(mktemp /tmp/orizon-dist-upgrade.XXXXXX.log)"
apt-get dist-upgrade -y "${DPKG_OPTS[@]}" > "$UPGRADE_LOG" 2>&1 &
UPGRADE_PID=$!

while kill -0 "$UPGRADE_PID" 2>/dev/null; do
    sleep 5

    # A systemd-tty-ask-password-agent with nothing left in the queue has
    # no request to relay — always safe to kill once it's had a moment to
    # pick up whatever it was launched for.
    for pid in $(pgrep -f systemd-tty-ask-password-agent 2>/dev/null); do
        age=$(ps -o etimes= -p "$pid" 2>/dev/null | tr -d ' ')
        if [ -n "$age" ] && [ "$age" -ge 20 ] && [ -z "$(ls -A /run/systemd/ask-password/ 2>/dev/null)" ]; then
            log_warn "Killing stuck systemd-tty-ask-password-agent (pid $pid, no pending password request)"
            kill -9 "$pid" 2>/dev/null || true
        fi
    done

    # udevadm trigger/settle normally returns in well under a second —
    # give it a full minute before assuming it's actually stuck.
    for pid in $(pgrep -f "udevadm (trigger|settle)" 2>/dev/null); do
        age=$(ps -o etimes= -p "$pid" 2>/dev/null | tr -d ' ')
        if [ -n "$age" ] && [ "$age" -ge 60 ]; then
            log_warn "Killing stuck udevadm process (pid $pid, running ${age}s)"
            kill -9 "$pid" 2>/dev/null || true
        fi
    done
done

wait "$UPGRADE_PID"
UPGRADE_STATUS=$?
cat "$UPGRADE_LOG"
rm -f "$UPGRADE_LOG"

if [ "$UPGRADE_STATUS" -ne 0 ]; then
    log_warn "apt-get dist-upgrade reported errors — repairing with dpkg --configure -a"
    dpkg --configure -a 2>/dev/null || true
    apt-get install -f -y 2>/dev/null || true
fi
log_ok "System packages upgraded"

# ── 5. Re-apply ORIZON branding/theme/config — same as a fresh install ────
# install-kde.sh is written defensively (mkdir -p, cp ... || true), so
# re-running it only refreshes what changed between versions instead of
# breaking anything already in place.
log_step "Re-applying ORIZON branding, theme and scripts..."
# First the widgets and a restart of Plasma: the long installation below (apt, Bazaar, building the style) can take a while,
# and the new start menus should not wait for it.
[ -f "$ORIZON_DIR/fix-menus.sh" ] && bash "$ORIZON_DIR/fix-menus.sh" --quick || true
bash "$INSTALL_SCRIPT"
log_ok "ORIZON layer re-applied"

# ── 6. Live-reload Plasma instead of forcing a logout ──────────────────────
if id -u "$REAL_USER" >/dev/null 2>&1; then
    USER_ID=$(id -u "$REAL_USER")
    USER_RUNTIME_DIR="/run/user/$USER_ID"
    if [ -S "$USER_RUNTIME_DIR/bus" ]; then
        log_step "Reloading Plasma Shell to pick up the update..."
        # plasmashell has to be started with the display of the running session: Wayland socket and/or X11 display
        SESSION_ENV=(XDG_RUNTIME_DIR="$USER_RUNTIME_DIR" DBUS_SESSION_BUS_ADDRESS="unix:path=$USER_RUNTIME_DIR/bus")
        WL_SOCK="$(cd "$USER_RUNTIME_DIR" 2>/dev/null && ls -1 wayland-* 2>/dev/null | grep -v '\.lock$' | head -1)"
        if [ -n "$WL_SOCK" ]; then
            SESSION_ENV+=(WAYLAND_DISPLAY="$WL_SOCK" XDG_SESSION_TYPE=wayland QT_QPA_PLATFORM=wayland)
            log_ok "Session: Wayland ($WL_SOCK)"
        else
            SESSION_ENV+=(XDG_SESSION_TYPE=x11)
            log_ok "Session: X11"
        fi
        # XWayland / X11 display (applications that still use X11)
        XSOCK="$(ls -1 /tmp/.X11-unix 2>/dev/null | grep -E '^X[0-9]+$' | head -1)"
        [ -n "$XSOCK" ] && SESSION_ENV+=(DISPLAY=":${XSOCK#X}")
        RUN_AS_USER=(sudo -u "$REAL_USER" "${SESSION_ENV[@]}")

        "${RUN_AS_USER[@]}" kbuildsycoca6 --noincremental 2>/dev/null || \
        "${RUN_AS_USER[@]}" kbuildsycoca5 --noincremental 2>/dev/null || true

        "${RUN_AS_USER[@]}" gtk-update-icon-cache -f ~/.local/share/icons/hicolor 2>/dev/null || true
        "${RUN_AS_USER[@]}" rm -f ~/.cache/icon-cache.kcache 2>/dev/null || true
        "${RUN_AS_USER[@]}" rm -rf ~/.cache/plasma-svgelements-* 2>/dev/null || true

        # One tested way to restart the shell (orizon-restart-plasma): it takes the environment of the running session, makes sure
        # the old shell is really gone, drops the QML cache, starts the new one, WATCHES that it stays up, and puts the default
        # panel back if it does not. (The commands that were here started it blindly, with a thin environment.)
        if [ -x /opt/orizon/scripts/orizon-restart-plasma.sh ]; then
            "${RUN_AS_USER[@]}" bash /opt/orizon/scripts/orizon-restart-plasma.sh || log_warn "Plasma did not come back by itself: run  orizon-restart-plasma"
        else
            log_warn "orizon-restart-plasma is missing: log out and log in to see the update"
        fi
        log_ok "Plasma Shell reloaded"
    fi
fi

# ── 7. Cleanup ──────────────────────────────────────────────────────────────
log_step "Cleaning up..."
apt-get autoremove -y -qq
apt-get autoclean -qq
log_ok "Done"

# ── 8. Report the result ────────────────────────────────────────────────────
NEW_VERSION="$(orizon_version)"

echo ""
if [ "$CURRENT_VERSION" != "$NEW_VERSION" ]; then
    echo -e "  ${GREEN}${BOLD}✓ ORIZON updated: ${CURRENT_VERSION} → ${NEW_VERSION}${NC}"
else
    echo -e "  ${GREEN}${BOLD}✓ ORIZON is already on the latest version (${NEW_VERSION})${NC}"
fi
log_warn "SDDM/login-screen theme changes only take effect after your next login."
if [ -f /var/run/reboot-required ]; then
    echo -e "  ${YELLOW}⚠ A reboot is required (kernel or system libs were updated):${NC} ${BOLD}sudo reboot${NC}"
fi
echo ""
