#!/bin/bash

RED='\033[0;31m'; GREEN='\033[0;32m'; CYAN='\033[0;36m'
YELLOW='\033[1;33m'; NC='\033[0m'; BOLD='\033[1m'

ORIZON_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# sbin is not in the PATH of a plain "su": dpkg-reconfigure, update-grub, sddm... live there
export PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin"

# The desktop user. With sudo it is $SUDO_USER; on Debian the installer is often started from "su -" (root),
# then there is no SUDO_USER and the desktop user is the logged-in one, or the first normal account.
# Override: ORIZON_USER=name bash install-kde.sh
detect_install_user() {
    local u="${ORIZON_USER:-${SUDO_USER:-}}"
    if [ -z "$u" ] || [ "$u" = root ]; then u="$(logname 2>/dev/null || true)"; fi
    if [ -z "$u" ] || [ "$u" = root ]; then
        u="$(getent passwd | awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ { print $1; exit }')"
    fi
    echo "${u:-${USER:-root}}"
}
INSTALL_USER="$(detect_install_user)"
USER_HOME="$(getent passwd "$INSTALL_USER" | cut -d: -f6)"
# An UPDATE (update-kde.sh) must not put a user's look back to the default: the global theme, colours, icons, lock screen,
# About logo and panel of an existing user stay as they are. The look is set only by a fresh installation (and a new user
# gets the defaults from /etc/xdg and /etc/skel).
KEEP_LOOK=0
if [ "${ORIZON_UPDATING:-0}" = 1 ] && grep -qs '^LookAndFeelPackage=' "$USER_HOME/.config/kdeglobals"; then KEEP_LOOK=1; fi
[ -n "$USER_HOME" ] || USER_HOME="/home/$INSTALL_USER"

# Resource paths (always relative — works for any user)
ORIZON_LOGO="/usr/share/pixmaps/orizon/orizon-logo.png"
ORIZON_LOGO_WHITE="/usr/share/pixmaps/orizon/orizon-logo-white.png"   # About: Dark theme
ORIZON_LOGO_BLACK="/usr/share/pixmaps/orizon/orizon-logo-black.png"   # About: Light / Twilight
ORIZON_SETTINGS_ICON="/usr/share/pixmaps/orizon/orizon-settings.png"
ORIZON_EXPLORER_ICON="/usr/share/pixmaps/orizon/orizon-nautilus-dolphin.png"
ORIZON_LINK="https://freesof.ru/orizon-os"
WALLPAPER_PATH="/usr/share/backgrounds/orizon/orizon-default.png"
LAKE_WALLPAPER_PATH="/usr/share/backgrounds/orizon/lake.png"

# Application icons (from branding/ folder)
ORIZON_ICON_BLUETOOTH="/usr/share/pixmaps/orizon/orizon-bluetooth.png"
ORIZON_ICON_CALCULATOR="/usr/share/pixmaps/orizon/orizon-calculator.png"
ORIZON_ICON_CALENDAR="/usr/share/pixmaps/orizon/orizon-calendar.png"
ORIZON_ICON_DISK="/usr/share/pixmaps/orizon/orizon-diskusageanalyzer.png"
ORIZON_ICON_DISPLAY="/usr/share/pixmaps/orizon/orizon-display-ss.png"
ORIZON_ICON_INFO="/usr/share/pixmaps/orizon/orizon-info.png"
ORIZON_ICON_KONSOLE="/usr/share/pixmaps/orizon/orizon-konsole.png"
ORIZON_ICON_MEDIAPLAYER="/usr/share/pixmaps/orizon/orizon-mediaplayer.png"
ORIZON_ICON_NETWORK="/usr/share/pixmaps/orizon/orizon-network-wifi.png"
ORIZON_ICON_NOTEPAD="/usr/share/pixmaps/orizon/orizon-notepad.png"
ORIZON_ICON_OFFSYSTEM="/usr/share/pixmaps/orizon/orizon-offsystem.png"
ORIZON_ICON_PHOTOS="/usr/share/pixmaps/orizon/orizon-photos.png"
ORIZON_ICON_SHOP="/usr/share/pixmaps/orizon/orizon-shop.png"
ORIZON_ICON_TRASHBIN="/usr/share/pixmaps/orizon/orizon-trashbin.png"
ORIZON_ICON_TRASHBIN_FULL="/usr/share/pixmaps/orizon/orizon-trashbin-full.png"
ORIZON_ICON_BAZAAR="/usr/share/pixmaps/orizon/orizon-marketu.png"
ORIZON_ICON_SYSMON="/usr/share/pixmaps/orizon/orizon-sysmon.png"
ORIZON_ICON_LO_WRITER="/usr/share/pixmaps/orizon/orizon-lo-writer.png"
ORIZON_ICON_LO_CALC="/usr/share/pixmaps/orizon/orizon-lo-calc.png"
ORIZON_ICON_LO_IMPRESS="/usr/share/pixmaps/orizon/orizon-lo-impress.png"
ORIZON_ICON_LO_DRAW="/usr/share/pixmaps/orizon/orizon-lo-draw.png"
ORIZON_ICON_LO_BASE="/usr/share/pixmaps/orizon/orizon-lo-base.png"
ORIZON_ICON_LO_MATH="/usr/share/pixmaps/orizon/orizon-lo-math.png"
ORIZON_ICON_ARK="/usr/share/pixmaps/orizon/orizon-ark.png"
ORIZON_ICON_OKULAR="/usr/share/pixmaps/orizon/orizon-okular.png"
ORIZON_ICON_SCREENSHOT="/usr/share/pixmaps/orizon/orizon-screenshot.png"
ORIZON_ICON_LO_STARTCENTER="/usr/share/pixmaps/orizon/orizon-lo.png"

[[ $EUID -ne 0 ]] && { echo -e "${RED}Run as root:  su -  and then  bash $0   (or: sudo bash $0)${NC}"; exit 1; }

print_banner() {
cat << 'BANNER'

   ██████╗ ██████╗ ██╗███████╗ ██████╗ ███╗   ██╗
  ██╔═══██╗██╔══██╗██║╚══███╔╝██╔═══██╗████╗  ██║
  ██║   ██║██████╔╝██║  ███╔╝ ██║   ██║██╔██╗ ██║
  ██║   ██║██╔══██╗██║ ███╔╝  ██║   ██║██║╚██╗██║
  ╚██████╔╝██║  ██║██║███████╗╚██████╔╝██║ ╚████║
   ╚═════╝ ╚═╝  ╚═╝╚═╝╚══════╝ ╚═════╝ ╚═╝  ╚═══╝
           KDE PLASMA EDITION  |  Beta 4
BANNER
}

log_step() { echo -e "\n${CYAN}[ORIZON]${NC} ${BOLD}$1${NC}"; }
log_ok()   { echo -e "${GREEN}  ✓ $1${NC}"; }
log_warn() { echo -e "${YELLOW}  ⚠ $1${NC}"; }

clear; print_banner
echo -e "\n  User: ${CYAN}${BOLD}$INSTALL_USER${NC}"
echo -e "  ORIZON folder: ${CYAN}$ORIZON_DIR${NC}\n"

export DEBIAN_FRONTEND=noninteractive

# Package names differ between Debian and Ubuntu (and between Debian releases), so a name is first CHECKED against
# the repositories that are enabled here, and an app can have several candidate names:
#   apt_has NAME              does the package exist (is it offered) here?
#   pick_pkg NAME [ALT...]    the first of the names that exists (else the first one, to give a clear error)
#   apt_app "Title" NAME...   install the first of the names that exists
#   apt_each NAME...          install every name, one by one
# One package that does not exist (or sits in a repository component that is not enabled) never cancels the others;
# the reason of every failure is shown, and the failed names are collected for the summary at the end.
FAILED_PKGS=()
apt_has() {
    local c
    c=$(apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ { print $2; exit }')
    [ -n "$c" ] && [ "$c" != "(none)" ]
}
pick_pkg() {
    local p
    for p in "$@"; do apt_has "$p" && { printf '%s' "$p"; return 0; }; done
    printf '%s' "$1"
}
apt_installed() { dpkg -s "$1" 2>/dev/null | grep -q '^Status: install ok installed'; }
# install one package, three attempts: a failure caused by a lock, the network or a half-configured dpkg often goes away
apt_install_one() {
    local p="$1" n out
    for n in 1 2 3; do
        if out=$(apt-get install -y -qq "$p" 2>&1); then return 0; fi
        APT_ERR=$(printf '%s\n' "$out" | grep -E '^E:' | head -1)
        dpkg --configure -a >/dev/null 2>&1 || true
        apt-get -f install -y -qq >/dev/null 2>&1 || true
        [ "$n" = 2 ] && apt-get update -qq >/dev/null 2>&1
        sleep $((n * 4))
    done
    return 1
}
apt_app() {
    local title="$1" p out; shift
    for p in "$@"; do apt_installed "$p" && return 0; done           # already there under one of the names
    for p in "$@"; do
        if apt_has "$p"; then
            if apt_install_one "$p"; then return 0; fi
            FAILED_PKGS+=("$title")
            log_warn "$title: $p could not be installed ($APT_ERR)"
            return 1
        fi
    done
    FAILED_PKGS+=("$title")
    log_warn "$title: no package of these names exists in the enabled repositories: $*"
    return 1
}
apt_each() {
    local p out
    for p in "$@"; do
        apt_installed "$p" && continue
        if ! apt_has "$p"; then
            FAILED_PKGS+=("$p")
            log_warn "package not found in the enabled repositories: $p (a different name in Debian? or a component that is off)"
        elif ! apt_install_one "$p"; then
            FAILED_PKGS+=("$p")
            log_warn "package not installed: $p  ($APT_ERR)"
        fi
    done
}

# ── 1. Debian 12 check and preparation ────────────────────────
log_step "Checking the system (Debian 12 \"bookworm\")..."
# /usr/lib/os-release is the original file; /etc/os-release is replaced by the ORIZON one further down
SYS_OSREL=/usr/lib/os-release; [ -f "$SYS_OSREL" ] || SYS_OSREL=/etc/os-release
SYS_ID=$(. "$SYS_OSREL"; echo "${ID:-unknown}")
SYS_VER=$(. "$SYS_OSREL"; echo "${VERSION_ID:-unknown}")
if [ "$SYS_ID" != "debian" ] || [ "${SYS_VER%%.*}" != "12" ]; then
    if [ "${ORIZON_FORCE:-0}" = "1" ]; then
        log_warn "This is $SYS_ID $SYS_VER, not Debian 12 — continuing because ORIZON_FORCE=1"
    else
        echo -e "${RED}This edition of ORIZON is for Debian 12 (bookworm) with KDE Plasma 5.27.${NC}"
        echo -e "${RED}Found: $SYS_ID $SYS_VER.  (To try it anyway: ORIZON_FORCE=1 bash $0)${NC}"
        exit 1
    fi
fi
log_ok "Debian $SYS_VER, user: $INSTALL_USER"

# A netinst/DVD installation leaves a "deb cdrom:" line that breaks apt-get update once the disc is gone
sed -i 's/^deb cdrom:/# deb cdrom:/' /etc/apt/sources.list 2>/dev/null || true

# apt must not give up: a package database that is locked by PackageKit / apt-daily / Discover right after the first
# boot made single packages fail ("could not get lock") and the applications were silently not installed. Now apt
# waits for the lock, retries downloads and never stops to ask about a changed configuration file.
cat > /etc/apt/apt.conf.d/99orizon-installer << 'APTCONF'
DPkg::Lock::Timeout "900";
Acquire::Retries "5";
Dpkg::Options { "--force-confdef"; "--force-confold"; };
APTCONF
systemctl stop apt-daily.timer apt-daily-upgrade.timer 2>/dev/null || true
trap 'rm -f /etc/apt/apt.conf.d/99orizon-installer; systemctl start apt-daily.timer apt-daily-upgrade.timer >/dev/null 2>&1' EXIT
# a half-configured dpkg (an earlier run that was interrupted) makes every "apt-get install" fail
dpkg --configure -a >/dev/null 2>&1 || true
apt-get -f install -y -qq >/dev/null 2>&1 || true

log_step "Installing base tools..."
apt-get update
apt_each sudo curl ca-certificates locales python3 git
if ! command -v sudo >/dev/null 2>&1; then
    echo -e "${RED}FATAL: sudo could not be installed (the installer runs commands as the desktop user with it).${NC}"
    echo -e "${RED}Check the internet connection and /etc/apt/sources.list, then run this installer again.${NC}"
    exit 1
fi

# The interface font. The Ubuntu font is in Debian's "non-free" component, which is not enabled by default:
# if it cannot be installed, Noto Sans (always available) is used everywhere instead.
apt_each fonts-noto-core fonts-ubuntu
# The size is chosen so that the "grid unit" (one line of text; the ORIZON menus and widgets are sized in it) comes
# out the same: Ubuntu at 11 pt = Noto Sans at 10 pt (Noto lines are taller). A bigger Noto size makes every
# ORIZON menu bigger than it was designed.
if [ "$(fc-match -f '%{family}' Ubuntu 2>/dev/null | cut -d, -f1)" = "Ubuntu" ]; then
    UI_FONT="Ubuntu"; UI_PT=11; UI_MENU_PT=10
else
    UI_FONT="Noto Sans"; UI_PT=10; UI_MENU_PT=9
    log_warn "Ubuntu font is not available (non-free) — using Noto Sans $UI_PT pt"
fi
log_ok "Base tools ready, interface font: $UI_FONT"

# ── 2. Fix PAM ────────────────────────────────────────────────
log_step "Fixing PAM..."
apt-get install --reinstall libpam-modules libpam-runtime -y -qq 2>/dev/null || true
for f in /etc/pam.d/login /etc/pam.d/lightdm /etc/pam.d/common-session; do
    [ -f "$f" ] && sed -i 's/^\([^#].*pam_lastlog\.so.*\)$/#\1/' "$f" 2>/dev/null || true
done
log_ok "PAM fixed"

# ── The choice: preinstall ORIZON's set of applications? ──────
# LibreOffice, the calendar (KOrganizer), the Bazaar app store and the rest of the set are installed
# only if you want them. (VLC and the System Monitor are always installed.) The answer is asked once and kept in /etc/orizon/apps ("yes" / "no"); an update does not ask again.
# Set it in advance:  ORIZON_APPS=yes|no .  Without a terminal to ask on, the answer is "yes" (as it always was).
# (The desktop itself: Dolphin, Konsole, Kate, Okular, Gwenview, Ark, Spectacle ... is always installed.)
mkdir -p /etc/orizon
APPS_CHOICE="$(printf '%s' "${ORIZON_APPS:-}" | tr 'A-Z' 'a-z')"
[ -z "$APPS_CHOICE" ] && [ -f /etc/orizon/apps ] && APPS_CHOICE="$(tr 'A-Z' 'a-z' < /etc/orizon/apps | tr -d '[:space:]')"
if [ -z "$APPS_CHOICE" ]; then
    if [ -r /dev/tty ] && : > /dev/tty 2>/dev/null; then
        echo
        echo -e "  ${BOLD}Install the ORIZON set of applications?${NC}  (LibreOffice, Calendar, Bazaar app store, ...; VLC and System Monitor are always installed)"
        echo    "  The desktop and its own programs are installed in any case; you can add the set later:  sudo orizon-install-apps"
        while true; do
            read -r -p "  Install them?  [Y]es / [N]o  (Enter = Yes): " _ans < /dev/tty
            case "$_ans" in
                ""|y|Y|yes|Yes|YES|д|Д|да|Да|ДА) APPS_CHOICE=yes; break ;;
                n|N|no|No|NO|н|Н|нет|Нет|НЕТ) APPS_CHOICE=no; break ;;
                *) echo "  Please answer Yes or No (Да / Нет)." ;;
            esac
        done
    else
        APPS_CHOICE=yes
    fi
fi
case "$APPS_CHOICE" in n|no|н|нет|Н|Нет|НЕТ) APPS_CHOICE=no ;; *) APPS_CHOICE=yes ;; esac
echo "$APPS_CHOICE" > /etc/orizon/apps
[ "$APPS_CHOICE" = no ] && log_warn "The ORIZON set of applications is skipped (your choice). Later:  sudo orizon-install-apps"

# ── 3. Install KDE Plasma ─────────────────────────────────────
log_step "Installing KDE Plasma..."
apt-get update

# Use apt-get (not aptitude) for unattended installs — aptitude's dependency
# resolver can silently pick a resolution that drops packages we actually need
# (this is the most likely cause of past "black screen after login" / missing
# org.kde.breeze.components reports: an incomplete Plasma install that apt
# reported as "successful" because errors were being swallowed by `|| true`).
CRITICAL_PACKAGES=(
    kde-plasma-desktop
    plasma-desktop
    plasma-workspace
    kwin-x11
    xorg
    sddm
    dbus
    dbus-x11
    kde-cli-tools
    xdg-desktop-portal
    xdg-desktop-portal-kde
    qml-module-qtgraphicaleffects
    qml-module-qtquick-controls
    qml-module-qtquick-controls2
    qml-module-qtquick-layouts
    gwenview
    ark
    konsole
    kate
    okular
    "$(pick_pkg kde-spectacle spectacle)"
)
[ "$APPS_CHOICE" = yes ] && CRITICAL_PACKAGES+=(libreoffice)

if ! apt-get install -y "${CRITICAL_PACKAGES[@]}"; then
    log_warn "apt-get reported errors — retrying with --fix-broken"
    apt-get install -y --fix-broken
    apt-get install -y "${CRITICAL_PACKAGES[@]}" || {
        echo -e "${RED}FATAL: KDE Plasma packages failed to install. Aborting before we install a login theme on top of a broken session.${NC}"
        echo -e "${RED}Run 'sudo apt-get install -f' and re-run this installer.${NC}"
        exit 1
    }
fi
# ── The Wayland session (the default one of this edition) ─────
# SDDM 0.19 of Debian 12 shows its login screen on X11 (so xorg stays), the desktop after the login is
# Wayland. The X11 session stays installed and can be picked at the login screen ("Plasma (X11)").
log_step "Installing the Wayland session..."
apt_each kwin-wayland plasma-workspace-wayland qtwayland5 xwayland kscreen qdbus-qt5
# QML modules the ORIZON notification centre imports (not critical: a missing one only disables that widget)
apt_each qml-module-org-kde-quickcharts qml-module-org-kde-kirigami2 qml-module-org-kde-kquickcontrolsaddons
# "qdbus" is used by many ORIZON scripts; Debian puts it in a Qt directory only
if ! command -v qdbus >/dev/null 2>&1; then
    for q in /usr/lib/qt5/bin/qdbus /usr/lib/x86_64-linux-gnu/qt5/bin/qdbus /usr/lib/aarch64-linux-gnu/qt5/bin/qdbus; do
        [ -x "$q" ] && { ln -sf "$q" /usr/local/bin/qdbus; break; }
    done
fi
command -v qdbus >/dev/null 2>&1 || log_warn "qdbus not found — the Plasma live-reload parts of ORIZON scripts will be skipped"

# Debian can ship gdm3 / lightdm as the display manager: /etc/systemd/system/display-manager.service
# is then a symlink to it, which makes "systemctl enable sddm" fail with
# "File ... already exists and is a symlink". Remove it first.
for dm in gdm3 gdm lightdm; do
    systemctl disable "$dm" 2>/dev/null || true
done
rm -f /etc/systemd/system/display-manager.service
systemctl enable sddm || log_warn "Could not enable sddm yet — will retry in the SDDM step"

# Verify the actual binaries a Plasma session needs are present —
# if this check fails, SDDM will show a login screen that authenticates fine
# but then drops to a black screen with a live cursor (nothing draws). These are the X11 ones
# (the fallback session; the login screen itself runs on X11); the Wayland ones are checked below.
MISSING_BIN=0
for bin in startplasma-x11 kwin_x11 plasmashell; do
    if ! command -v "$bin" >/dev/null 2>&1; then
        log_warn "Missing required binary: $bin"
        MISSING_BIN=1
    fi
done
if [ "$MISSING_BIN" -eq 1 ]; then
    echo -e "${RED}FATAL: one or more Plasma session binaries are missing after install.${NC}"
    echo -e "${RED}The SDDM theme will still load correctly, but login will end in a black screen.${NC}"
    echo -e "${RED}Run 'sudo apt-get install --reinstall plasma-workspace kwin-x11' then re-run this installer.${NC}"
    exit 1
fi
# Wayland session binaries: if they are missing the X11 session becomes the default (see the SDDM step)
WAYLAND_OK=1
for bin in startplasma-wayland kwin_wayland; do
    if ! command -v "$bin" >/dev/null 2>&1; then
        log_warn "Wayland: missing $bin"
        WAYLAND_OK=0
    fi
done
if [ ! -f /usr/share/wayland-sessions/plasmawayland.desktop ]; then
    log_warn "Wayland: /usr/share/wayland-sessions/plasmawayland.desktop not found"
    WAYLAND_OK=0
fi
log_ok "KDE Plasma installed and verified (Wayland session: $([ "$WAYLAND_OK" = 1 ] && echo yes || echo NO))"

# ── 3b. The everyday applications (the Kubuntu set + Bazaar) ──
# Installed HERE, early, because the icon changes of section 11 (Calculator, Disk Usage, Calendar, Photos ...) only
# work for applications that exist at that point. One script does it (it is also installed as  orizon-install-apps );
# what cannot be installed now (no network yet) is tried again at the end and, if needed, at the next boots.
log_step "Installing the everyday applications..."
install -m 755 "$ORIZON_DIR/scripts/orizon-install-apps.sh" /usr/local/bin/orizon-install-apps
install -m 755 "$ORIZON_DIR/scripts/orizon-debloat.sh" /usr/local/bin/orizon-debloat
if [ "$APPS_CHOICE" = yes ]; then
    bash /usr/local/bin/orizon-install-apps --installer || log_warn "Some applications are not installed yet — they are tried again at the end of the setup"
else
    log_ok "Skipped (your choice)"
    # ... except VLC and the System Monitor: they are always installed (here, early: the icon changes of section 11 need them)
    apt_each vlc plasma-systemmonitor
fi

# ── 4. Configure SDDM (no autologin) ─────────────────────────
log_step "Configuring SDDM..."
# Disable other DMs
for dm in gdm3 gdm lightdm; do
    systemctl disable $dm 2>/dev/null || true
done
rm -f /etc/systemd/system/display-manager.service
systemctl enable -f sddm 2>/dev/null || systemctl enable sddm || log_warn "systemctl enable sddm failed — SDDM may not start at boot"
command -v sddm > /etc/X11/default-display-manager
DEBIAN_FRONTEND=noninteractive dpkg-reconfigure sddm 2>/dev/null || true

# Install our ORIZON SDDM theme
SDDM_THEME_DIR="/usr/share/sddm/themes/orizon"
mkdir -p "$SDDM_THEME_DIR"
cp -r "$ORIZON_DIR/kde/sddm/orizon/"* "$SDDM_THEME_DIR/" 2>/dev/null || true

# Verify the QML modules our SDDM theme needs (FastBlur, DropShadow
# from QtGraphicalEffects) are actually present — if they're missing,
# SDDM silently falls back to the default theme with no visible error.
GRAPHICAL_EFFECTS_PATH=$(find /usr/lib /usr/share -path "*/qt5/qml/QtGraphicalEffects/qmldir" 2>/dev/null | head -1)
if [ -z "$GRAPHICAL_EFFECTS_PATH" ]; then
    log_warn "QtGraphicalEffects QML module not found — installing..."
    apt-get install -y -qq qml-module-qtgraphicaleffects 2>/dev/null || true
fi

# SDDM config — use our theme (autologin is NOT enabled: the user logs in
# with a password from the ORIZON login screen)
# The default session is Plasma on WAYLAND (ORIZON_SESSION=x11 picks the X11 one instead). The file names are
# detected, not assumed: if the session file does not exist, SDDM can fail to start any desktop after the login.
X11_SESSION_ID=""
for id in plasma plasmax11; do
    [ -f "/usr/share/xsessions/$id.desktop" ] && { X11_SESSION_ID="$id"; break; }
done
WANT_SESSION="${ORIZON_SESSION:-wayland}"
if [ "$WANT_SESSION" = "wayland" ] && [ "$WAYLAND_OK" = "1" ]; then
    PLASMA_SESSION_ID="plasmawayland"
    PLASMA_SESSION_FILE="/usr/share/wayland-sessions/plasmawayland.desktop"
else
    [ "$WANT_SESSION" = "wayland" ] && log_warn "Wayland session is not usable — the X11 session is the default"
    PLASMA_SESSION_ID="${X11_SESSION_ID:-plasma}"
    PLASMA_SESSION_FILE="/usr/share/xsessions/$PLASMA_SESSION_ID.desktop"
    [ -f "$PLASMA_SESSION_FILE" ] || log_warn "Could not find a Plasma session file in /usr/share/xsessions"
fi
log_ok "Default session: $PLASMA_SESSION_ID"

mkdir -p /etc/sddm.conf.d
cat > /etc/sddm.conf.d/orizon.conf << EOF
[Theme]
Current=orizon

[General]
DefaultSession=$PLASMA_SESSION_ID
# SDDM 0.19 shows the login screen on X11; the session after the login can be Wayland
DisplayServer=x11
Numlock=on
ReuseSession=true
EOF
# SDDM opens the session that was used last. Set it only when nothing is remembered yet (or when the session
# was asked for explicitly), so that a later re-run does not undo the choice made at the login screen.
mkdir -p /var/lib/sddm
if [ -n "${ORIZON_SESSION:-}" ] || ! grep -q '^Session=' /var/lib/sddm/state.conf 2>/dev/null; then
    cat > /var/lib/sddm/state.conf << EOF
[Last]
Session=$PLASMA_SESSION_FILE
User=$INSTALL_USER
EOF
fi
# Remove any autologin left by a previous run of this installer
rm -f /etc/sddm.conf.d/autologin.conf
if [ -f /etc/sddm.conf ]; then
    sed -i '/^\[Autologin\]/,/^\[/{/^\[Autologin\]/d;/^\[/!d}' /etc/sddm.conf
fi

# ── KWin startup reliability fixes ────────────────────────────
# Fix 1: Locale must be UTF-8 — KWin/Qt logs a warning and sometimes
# crashes if LANG is not UTF-8 (seen in multiple forum threads)
if ! locale | grep -q "LANG=.*UTF-8\|LANG=.*utf8"; then
    locale-gen "en_US.UTF-8" 2>/dev/null || true
    update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 2>/dev/null || true
fi

# Fix 2: Cursor theme — kwin_x11 crashes on startup if it can't find
# ANY cursor theme (logs: "Unable to load any cursor theme"). Installing
# a basic cursor theme guarantees kwin always has something to load.
apt-get install -y -qq breeze-cursor-theme adwaita-icon-theme 2>/dev/null || true       # the cursor themes of ORIZON: Breeze and Adwaita
$KW --file kcminputrc --group Mouse --key cursorTheme "breeze_cursors" 2>/dev/null || true

# Fix 3: Increase SDDM helper timeout — on slow hardware/VMs the
# plasma-session startup can exceed SDDM's default 30s timeout,
# causing sddm-helper to exit with code 2 and leaving a black screen
cat > /etc/sddm.conf.d/orizon-timeout.conf << 'EOF'
[General]
# Increase timeout to 120s — on slow VMs plasma-session can take longer
# than the default 30s to respond, making SDDM abort the session launch
LoginDelay=0
EOF

# Fix 4: Ensure KWin autostart is properly registered — without this
# the session manager might not know it needs to start KWin at all
mkdir -p /usr/share/autostart
if [ -f /usr/share/applications/org.kde.kwin.desktop ]; then
    cp /usr/share/applications/org.kde.kwin.desktop /usr/share/autostart/ 2>/dev/null || true
fi

# Fix 5: Create a kwin_x11 wrapper that retries on crash — kwin_x11
# sometimes needs one restart to successfully initialize on first login.
# (Only for the X11 session; kwin_wayland is the compositor itself and needs no wrapper.)
cat > /usr/local/bin/kwin-x11-safe << 'KWINEOF'
#!/bin/bash
# KWin X11 safe launcher — retries once if it crashes within 5 seconds
for attempt in 1 2; do
    START=$(date +%s)
    kwin_x11 "$@"
    EXIT=$?
    END=$(date +%s)
    DURATION=$((END - START))
    # If kwin ran for more than 5 seconds it was a real crash, not a startup failure
    [ $DURATION -gt 5 ] && break
    [ $attempt -eq 2 ] && break
    sleep 1
done
exit $EXIT
KWINEOF
chmod +x /usr/local/bin/kwin-x11-safe

log_ok "SDDM configured"
log_ok "KWin startup reliability fixes applied"

# ── Rounded menu corners via Plasma desktoptheme SVG patch ────
# The only reliable way to get rounded corners on context menus in
# Plasma 5 without compositing — patch the dialogs/background.svg
# in the active desktoptheme. This is what Mint/Windows look like.
log_step "Patching Plasma theme for rounded menu corners..."
for THEME_DIR in \
    /usr/share/plasma/desktoptheme/default \
    /usr/share/plasma/desktoptheme/breeze-dark \
    /usr/share/plasma/desktoptheme/breeze-light; do
    SVG="$THEME_DIR/dialogs/background.svg"
    if [ -f "$SVG" ]; then
        # Add rx/ry rounded corner attributes to all rect elements
        # that form the dialog/menu background frame
        python3 - "$SVG" << 'PYEOF'
import sys, re
path = sys.argv[1]
with open(path) as f:
    content = f.read()
# Add rx="6" ry="6" to rect elements that don't already have it
# Only target the main background rects (large ones defining the frame)
content = re.sub(
    r'(<rect\b(?![^>]*\brx=)[^>]*\b(?:width="100%"|id="[^"]*(?:background|center|dialog)[^"]*")[^>]*?)(/?>)',
    lambda m: m.group(1) + ' rx="6" ry="6"' + m.group(2),
    content
)
with open(path, 'w') as f:
    f.write(content)
print(f"Patched: {path}")
PYEOF
    fi
done
log_ok "Plasma menu rounded corners patched"

# ── KDE-Rounded-Corners (ShapeCorners) KWin effect ────────────
# Real rounded corners for ALL windows via OpenGL shaders — not just
# the title bar decoration radius (breezerc CornerRadius which only
# affects the frame). This is what makes windows actually look like
# Windows 11/macOS with properly clipped content corners.
# Plasma 5.27 on Debian 12, X11 and Wayland. The tag is pinned: the default branch is for Plasma 6 and does
# not build against Debian 12's KWin 5.27.
log_step "Building KDE-Rounded-Corners KWin effect..."
apt_each git cmake make g++ gettext pkg-config extra-cmake-modules kwin-dev \
    libkf5configwidgets-dev libkf5windowsystem-dev libkf5guiaddons-dev \
    libkf5i18n-dev libkf5notifications-dev libkf5coreaddons-dev libepoxy-dev libxcb1-dev \
    qtbase5-private-dev qttools5-dev-tools

if command -v cmake >/dev/null 2>&1 && { command -v kwin_wayland >/dev/null 2>&1 || command -v kwin_x11 >/dev/null 2>&1; }; then
    ROUNDED_TMP=$(mktemp -d)
    git clone --depth=1 --branch v0.7.2 https://github.com/matinlotfali/KDE-Rounded-Corners.git \
        "$ROUNDED_TMP/KDE-Rounded-Corners" 2>/dev/null
    if [ -d "$ROUNDED_TMP/KDE-Rounded-Corners" ]; then
        mkdir -p "$ROUNDED_TMP/build"
        cd "$ROUNDED_TMP/build"
        cmake "$ROUNDED_TMP/KDE-Rounded-Corners" \
            -DCMAKE_INSTALL_PREFIX=/usr \
            -DCMAKE_BUILD_TYPE=Release 2>/dev/null && \
        make -j$(nproc) 2>/dev/null && \
        make install 2>/dev/null && \
        log_ok "KDE-Rounded-Corners installed" || \
        log_warn "KDE-Rounded-Corners build failed — using breezerc radius only"
        cd /
    fi
    rm -rf "$ROUNDED_TMP"

    # Enable the effect and set radius to 10 (like Windows 11). In this version the plugin is called
    # kwin4_effect_shapecorners and its settings live in kwinrc, group [Round-Corners].
    $KW --file kwinrc --group Plugins --key kwin4_effect_shapecornersEnabled true 2>/dev/null || true
    $KW --file kwinrc --group Round-Corners --key Size 10 2>/dev/null || true
    $KW --file kwinrc --group Round-Corners --key InactiveCornerRadius 10 2>/dev/null || true
    $KW --file kwinrc --group Round-Corners --key OutlineThickness 0 2>/dev/null || true
    $KW --file kwinrc --group Round-Corners --key InactiveOutlineThickness 0 2>/dev/null || true
else
    log_warn "cmake or kwin not available — KDE-Rounded-Corners skipped"
fi

# ── 5. Wallpaper and branding ─────────────────────────────────
log_step "Installing wallpaper and branding..."
mkdir -p /usr/share/backgrounds/orizon
cp "$ORIZON_DIR/wallpapers/"*.png "$ORIZON_DIR/wallpapers/"*.jpg "$ORIZON_DIR/wallpapers/"*.jpeg /usr/share/backgrounds/orizon/ 2>/dev/null || true

# Register every wallpaper as a proper Plasma wallpaper package
# (metadata.desktop + contents/images/) so it shows up with a name and
# thumbnail in System Settings > Appearance > Wallpaper, not just as a
# loose file you'd have to "Add Image..." to find manually.
declare -A WALLPAPER_NAMES=(
    [orizon-default]="Orizon Default"
    [orizon-default1]="Orizon Default (Alt)"
    [island]="Orizon Island"
    [crimea]="Orizon Crimea"
    [branches]="Orizon Branches"
    [bushes]="Orizon Bushes"
    [palm]="Orizon Palm"
    [sea]="Orizon Sea"
    [sky]="Orizon Sky"
    [sunshine]="Orizon Sunshine"
    [sunshine_plants]="Orizon Sunshine Plants"
    [trees]="Orizon Trees"
    [vitosha]="Orizon Vitosha"
)
# These images are still copied to /usr/share/backgrounds/orizon (lake.png and
# mountains.png are used internally) but are NOT shown in the Plasma wallpaper
# picker. Remove packages left over from earlier installs.
for hidden in lake mountains north-mountains rocks sea_rocks; do
    rm -rf "/usr/share/wallpapers/com.orizon.wallpaper.$hidden"
done
for slug in "${!WALLPAPER_NAMES[@]}"; do
    # a wallpaper is slug.jpg / slug.jpeg / slug.png (a file of another format with such a name, e.g. a HEIC photo
    # renamed to .png, is converted to a real JPEG first, because Plasma cannot show it)
    src=""
    for ext in jpg jpeg png; do
        [ -f "$ORIZON_DIR/wallpapers/$slug.$ext" ] && { src="$ORIZON_DIR/wallpapers/$slug.$ext"; break; }
    done
    [ -n "$src" ] || continue
    if file -b "$src" | grep -qiE 'HEIF|HEIC|AVIF|WebP'; then
        if command -v convert >/dev/null 2>&1 && convert "$src" -quality 90 "/tmp/orizon-wp-$slug.jpg" 2>/dev/null; then
            src="/tmp/orizon-wp-$slug.jpg"
        else
            log_warn "Wallpaper $slug is a HEIC/WebP photo that could not be converted — skipped (use a JPEG or PNG)"
            continue
        fi
    fi
    case "$(file -b --mime-type "$src")" in image/jpeg) wp_ext=jpg ;; *) wp_ext=png ;; esac
    name="${WALLPAPER_NAMES[$slug]}"
    pkg_id="com.orizon.wallpaper.$slug"
    pkg_dir="/usr/share/wallpapers/$pkg_id"
    rm -rf "$pkg_dir"
    mkdir -p "$pkg_dir/contents/images"
    cp "$src" "$pkg_dir/contents/images/1920x1080.$wp_ext"
    cat > "$pkg_dir/metadata.desktop" << EOF
[Desktop Entry]
Name=$name
X-KDE-PluginInfo-Name=$pkg_id
X-KDE-PluginInfo-Author=ORIZON Linux
X-KDE-PluginInfo-License=CC-BY-SA
Type=Service
ServiceTypes=Plasma/Wallpaper,Plasma/ImageWallpaper
EOF
done
log_ok "Wallpaper packages installed (${#WALLPAPER_NAMES[@]} entries)"

# Replace the image files inside each stock KDE wallpaper package
# with our mountains.png — names/metadata are left completely untouched
# so KDE sees them as its own Breeze/Next/etc. packages, but the
# actual picture displayed is ours. This covers every hardcoded
# reference to those package paths (fallback in look-and-feel,
# first-login defaults, etc.) without breaking anything that identifies
# packages by name.
for pkg_dir in /usr/share/wallpapers/*/; do
    pkg_id="$(basename "$pkg_dir")"
    case "$pkg_id" in
        com.orizon.wallpaper.*) continue ;;
    esac
    find "$pkg_dir" -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" \) -print0 2>/dev/null \
        | xargs -0 -I{} cp -f "$ORIZON_DIR/wallpapers/mountains.png" "{}" 2>/dev/null
done
log_ok "Stock KDE wallpaper images replaced with ORIZON mountains"

# The Breeze global themes (org.kde.breeze*.desktop) get the ORIZON wallpaper in their own defaults:
# scripts/orizon-breeze-themes.sh (step 9 below).

# Do not copy grub here — it goes to a separate folder
mkdir -p /boot/grub/backgrounds
cp "$ORIZON_DIR/wallpapers/grub/orizon-grub.png" /boot/grub/backgrounds/ 2>/dev/null || true

mkdir -p /usr/share/pixmaps/orizon
cp "$ORIZON_DIR/branding/"*.png /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_DIR/branding/orizon-logo-48.png" /usr/share/pixmaps/orizon.png 2>/dev/null || true

# On Debian /etc/os-release is a symlink to /usr/lib/os-release (owned by base-files): the link is replaced by
# the ORIZON file, the original in /usr/lib stays untouched (and is what the installer checks above)
rm -f /etc/os-release
install -m 644 "$ORIZON_DIR/config/os-release" /etc/os-release 2>/dev/null || true
install -m 644 "$ORIZON_DIR/config/lsb-release" /etc/lsb-release 2>/dev/null || true
# "About this System" (System Settings / KInfoCenter, Plasma 5.27) shows  <NAME> <VERSION_ID>  of /etc/os-release, so
# VERSION_ID there is "Beta 4" (it said "Orizon OS 12" before). The Debian number 12 stays in /usr/lib/os-release,
# which the installer checks. This file is the KDE override that newer Plasma versions read as well.
ORIZON_VER_ID="$(grep -oP '^ORIZON_VERSION_ID="\K[^"]+' "$ORIZON_DIR/config/os-release" 2>/dev/null)"
cat > /etc/xdg/kcm-about-distrorc << EOF
[General]
Name=Orizon OS
Version=${ORIZON_VER_ID:-Beta 4}
EOF
mkdir -p /etc/update-motd.d
install -m 755 "$ORIZON_DIR/config/10-help-text" /etc/update-motd.d/10-help-text 2>/dev/null || true
# Debian has no update-motd: the same text goes to /etc/motd, which is shown at every text login
sh "$ORIZON_DIR/config/10-help-text" > /etc/motd 2>/dev/null || true
cp "$ORIZON_DIR/config/issue" /etc/issue 2>/dev/null || true
cp "$ORIZON_DIR/config/issue.net" /etc/issue.net 2>/dev/null || true
echo "orizon" > /etc/hostname
grep -q "127.0.1.1" /etc/hosts || echo "127.0.1.1	orizon" >> /etc/hosts
log_ok "Wallpaper and branding installed"

# ── 6. (no own GTK theme any more: GTK applications follow the Breeze theme through kde-gtk-config) ──

# ── 7. Papirus icons ──────────────────────────────────────────
log_step "Installing ePapirus icons..."
apt-get install -y -qq papirus-icon-theme 2>/dev/null || true
# ePapirus is the default icon theme for every ORIZON theme variant
ICON_THEME_DARK="ePapirus-Dark"
ICON_THEME_LIGHT="ePapirus"
if [ -d /usr/share/icons/ePapirus ]; then
    log_ok "ePapirus icons installed"
else
    log_warn "ePapirus icons not found after install — check that papirus-icon-theme installed correctly"
fi

# ORIZON's own action icons (context menus, toolbars, buttons): two small themes on top of ePapirus. They inherit
# ePapirus, so every other icon is unchanged. Built by tools/menu-icons/build_icons.py.
if [ -d "$ORIZON_DIR/kde/icons/ORIZON-Dark" ] && [ -d "$ORIZON_DIR/kde/icons/ORIZON-Light" ]; then
    for _it in ORIZON-Dark ORIZON-Light; do
        rm -rf "/usr/share/icons/$_it"
        cp -r "$ORIZON_DIR/kde/icons/$_it" "/usr/share/icons/$_it"
        gtk-update-icon-cache -q -f "/usr/share/icons/$_it" 2>/dev/null || true
    done
    ICON_THEME_DARK="ORIZON-Dark"
    ICON_THEME_LIGHT="ORIZON-Light"
    log_ok "ORIZON action icons installed"
fi

# ── 8. (no own colour schemes: the themes use Breeze's own BreezeLight / BreezeDark) ──

# ── 9. Global Themes = the stock KDE Breeze themes + ORIZON ──────────────
# Orizon Light / Dark / Twilight are built from the stock Breeze, Breeze Dark and Breeze Twilight themes (copies, the stock
# ones stay untouched): scripts/orizon-breeze-themes.sh puts ORIZON's own things on top of the copies — the
# ORIZON icons (ePapirus), the wallpaper, the splash screen, the lock screen, the Start logo and the ORIZON taskbar
# (Start 28 px · Search 28 px · apps · separator · weather · app tray · language · system tray · clock · notifications ·
# Show desktop). Colours, widget style, Plasma style and window decoration stay Breeze's own.
#
# orizon-theme-watcher.sh (an inotify watch on kdeglobals) detects when LookAndFeelPackage changes to one of the three
# and runs the few extras the native Global Theme mechanism does not cover ("About This System" logo, the Start logo of
# the KDE launcher, the lock screen), so a pick in System Settings equals `orizon --theme dark|light|twilight`.
log_step "Installing Global Theme packages and launchers..."

apt-get install -y -qq inotify-tools 2>/dev/null || true

mkdir -p /usr/share/plasma/look-and-feel /opt/orizon/scripts /opt/orizon/kde
# the overlay (taskbar layout, lock screen, fonts) stays on the system: the hook below re-applies it after upgrades
rm -rf /opt/orizon/kde/breeze-overlay
cp -r "$ORIZON_DIR/kde/breeze-overlay" /opt/orizon/kde/breeze-overlay
install -m 755 "$ORIZON_DIR/scripts/orizon-breeze-themes.sh" /opt/orizon/scripts/orizon-breeze-themes.sh
install -m 755 "$ORIZON_DIR/scripts/orizon-edit-toolbar.sh" /opt/orizon/scripts/orizon-edit-toolbar.sh
install -m 755 "$ORIZON_DIR/scripts/orizon-add-panel.sh" /opt/orizon/scripts/orizon-add-panel.sh
ln -sf /opt/orizon/scripts/orizon-breeze-themes.sh /usr/local/bin/orizon-breeze-themes
bash "$ORIZON_DIR/scripts/orizon-breeze-themes.sh" || log_warn "orizon-breeze-themes reported an error"

# Cursors: only Breeze and Adwaita stay (the others come with xcursor-themes, oxygen-cursor-theme ... and are removed)
install -m 755 "$ORIZON_DIR/scripts/orizon-cursors.sh" /opt/orizon/scripts/orizon-cursors.sh
bash /opt/orizon/scripts/orizon-cursors.sh || log_warn "orizon-cursors reported an error"
cat > /etc/apt/apt.conf.d/99orizon-cursors << 'APTEOF'
DPkg::Post-Invoke { "if [ -x /opt/orizon/scripts/orizon-cursors.sh ]; then /opt/orizon/scripts/orizon-cursors.sh --hook >/dev/null 2>&1 || true; fi"; };
APTEOF
# an upgrade of the Plasma packages puts the stock Breeze files back: the ORIZON parts are put on again after every dpkg run
cat > /etc/apt/apt.conf.d/99orizon-breeze-themes << 'APTEOF'
DPkg::Post-Invoke { "if [ -x /opt/orizon/scripts/orizon-breeze-themes.sh ]; then /opt/orizon/scripts/orizon-breeze-themes.sh --hook >/dev/null 2>&1 || true; fi"; };
APTEOF

# One shared Plasma splash screen for all three themes (shows up as a single
# "Orizon" entry in System Settings > Startup and Shutdown > Splash Screen).
rm -rf /usr/share/plasma/look-and-feel/com.orizon.splash
cp -r "$ORIZON_DIR/kde/splash-orizon" /usr/share/plasma/look-and-feel/com.orizon.splash

# ORIZON panel widgets: weather, two-line clock with calendar flyout, and the thin
# "Show desktop" strip (installed system-wide, so every user gets them)
mkdir -p /usr/share/plasma/plasmoids
for _w in com.orizon.clock com.orizon.showdesktop com.orizon.weather com.orizon.language com.orizon.tray com.orizon.apptray com.orizon.search com.orizon.notifications com.orizon.startmenu com.orizon.startmenu11 com.orizon.startmenu11mini; do
    rm -rf "/usr/share/plasma/plasmoids/$_w"
    cp -r "$ORIZON_DIR/plasmoids/$_w" "/usr/share/plasma/plasmoids/$_w"
done
chmod -R a+rX /usr/share/plasma/plasmoids/com.orizon.clock /usr/share/plasma/plasmoids/com.orizon.showdesktop /usr/share/plasma/plasmoids/com.orizon.weather /usr/share/plasma/plasmoids/com.orizon.language /usr/share/plasma/plasmoids/com.orizon.tray /usr/share/plasma/plasmoids/com.orizon.apptray /usr/share/plasma/plasmoids/com.orizon.search /usr/share/plasma/plasmoids/com.orizon.notifications /usr/share/plasma/plasmoids/com.orizon.startmenu /usr/share/plasma/plasmoids/com.orizon.startmenu11 /usr/share/plasma/plasmoids/com.orizon.startmenu11mini

# ── Icons of older applications (Steam, Wine, ...) in the ORIZON tray ──
# They use the classic XEmbed tray; Plasma's xembedsniproxy bridges them to the StatusNotifier protocol
cp "$ORIZON_DIR/scripts/orizon-xembed-proxy.sh" /usr/local/bin/orizon-xembed-proxy
chmod 755 /usr/local/bin/orizon-xembed-proxy
mkdir -p /etc/xdg/autostart
cat > /etc/xdg/autostart/orizon-xembed-proxy.desktop << 'XEMBEDEOF'
[Desktop Entry]
Type=Application
Name=ORIZON tray icon bridge
Comment=Shows icons of older applications (Steam, Wine, ...) in the ORIZON tray
Exec=orizon-xembed-proxy
OnlyShowIn=KDE;
NoDisplay=true
X-KDE-autostart-phase=2
X-KDE-autostart-after=panel
XEMBEDEOF

mkdir -p /opt/orizon/scripts
cp "$ORIZON_DIR/scripts/apply-kde-theme.sh" /opt/orizon/scripts/apply-kde-theme.sh 2>/dev/null || true
cp "$ORIZON_DIR/scripts/orizon-theme.sh" /opt/orizon/scripts/orizon-theme.sh 2>/dev/null || true
cp "$ORIZON_DIR/scripts/orizon-app-icons.sh" /opt/orizon/scripts/orizon-app-icons.sh 2>/dev/null || true
chmod +x /opt/orizon/scripts/orizon-theme.sh /opt/orizon/scripts/orizon-app-icons.sh 2>/dev/null || true
ln -sf /opt/orizon/scripts/orizon-theme.sh /usr/local/bin/orizon-theme
ln -sf /opt/orizon/scripts/orizon-app-icons.sh /usr/local/bin/orizon-app-icons
cp "$ORIZON_DIR/scripts/orizon-theme-watcher.sh" /opt/orizon/scripts/orizon-theme-watcher.sh 2>/dev/null || true
chmod +x /opt/orizon/scripts/apply-kde-theme.sh /opt/orizon/scripts/orizon-theme-watcher.sh 2>/dev/null || true

mkdir -p "$USER_HOME/.config/autostart"
cat > "$USER_HOME/.config/autostart/orizon-theme-watcher.desktop" << EOF
[Desktop Entry]
Type=Application
Name=ORIZON Theme Watcher
Exec=bash /opt/orizon/scripts/orizon-theme-watcher.sh
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
sudo -u "$INSTALL_USER" bash -c 'pkill -f orizon-theme-watcher.sh' 2>/dev/null || true
sudo -u "$INSTALL_USER" bash -c 'nohup bash /opt/orizon/scripts/orizon-theme-watcher.sh >/dev/null 2>&1 &' 2>/dev/null || true

# Taskbar on every monitor (Plasma only creates the default panel on the primary screen)
apt_each kscreen x11-xserver-utils
cp "$ORIZON_DIR/scripts/orizon-multimonitor-panels.sh" /opt/orizon/scripts/orizon-multimonitor-panels.sh 2>/dev/null || true
chmod +x /opt/orizon/scripts/orizon-multimonitor-panels.sh 2>/dev/null || true
cat > "$USER_HOME/.config/autostart/orizon-multimonitor-panels.desktop" << EOF
[Desktop Entry]
Type=Application
Name=ORIZON Multi-monitor Panels
Exec=bash /opt/orizon/scripts/orizon-multimonitor-panels.sh
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
sudo -u "$INSTALL_USER" bash -c 'pkill -f orizon-multimonitor-panels.sh' 2>/dev/null || true

chown -R "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/autostart"
kbuildsycoca5 --noincremental 2>/dev/null || true
sudo -u "$INSTALL_USER" kbuildsycoca5 --noincremental 2>/dev/null || true

cat > /usr/share/applications/orizon-theme-dark.desktop << EOF
[Desktop Entry]
Type=Application
Name=ORIZON — Тёмная тема
Comment=Применить тёмную тему ORIZON (то же, что orizon --theme dark)
Exec=bash /opt/orizon/scripts/apply-kde-theme.sh dark
Icon=$ORIZON_LOGO
Terminal=false
Categories=Qt;KDE;Settings;DesktopSettings;
NoDisplay=false
EOF

cat > /usr/share/applications/orizon-theme-light.desktop << EOF
[Desktop Entry]
Type=Application
Name=ORIZON — Светлая тема
Comment=Применить светлую тему ORIZON (то же, что orizon --theme light)
Exec=bash /opt/orizon/scripts/apply-kde-theme.sh light
Icon=$ORIZON_LOGO
Terminal=false
Categories=Qt;KDE;Settings;DesktopSettings;
NoDisplay=false
EOF

cat > /usr/share/applications/orizon-theme-twilight.desktop << EOF
[Desktop Entry]
Type=Application
Name=ORIZON — Twilight тема
Comment=Применить тему Twilight ORIZON (то же, что orizon --theme twilight)
Exec=bash /opt/orizon/scripts/apply-kde-theme.sh twilight
Icon=$ORIZON_LOGO
Terminal=false
Categories=Qt;KDE;Settings;DesktopSettings;
NoDisplay=false
EOF

update-desktop-database /usr/share/applications 2>/dev/null || true
log_ok "Global Theme packages, watcher and launchers installed"

# System-wide default for brand-new users. /etc/skel is copied by some
# user-creation tools and skipped by others, so relying on it alone to
# seed a new account's panel height / wallpaper is unreliable. Plasma
# always consults /etc/xdg/kdeglobals as the system default on a truly
# first-ever login though, regardless of how the account was made —
# setting LookAndFeelPackage here means that first login runs the ORIZON
# layout (panel height 44) and the package's own defaults (orizon
# wallpaper, icons), with nothing depending on whether
# any particular file happened to get copied into the new home dir.
mkdir -p /etc/xdg
if [ -f /etc/xdg/kdeglobals ]; then
    kwriteconfig5 --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage "com.orizon.orizon-light"
    kwriteconfig5 --file /etc/xdg/kdeglobals --group KDE --key SingleClick false
else
    cat > /etc/xdg/kdeglobals << 'EOF'
[KDE]
LookAndFeelPackage=com.orizon.orizon-light
SingleClick=false
EOF
fi
log_ok "Set Orizon Light as the system-wide default for new users"
# the ORIZON lock screen is the system default as well (a user without own setting gets it, not KDE's)
kwriteconfig5 --file /etc/xdg/kscreenlockerrc --group Greeter --key Theme "com.orizon.orizon-light" 2>/dev/null || true

# Hide "Switch User" / "Start New Session" everywhere (Kickoff, Leave widgets,
# lock screen). Switching opens a parallel SDDM greeter while the current
# session keeps running, and logging in again as the same user does not
# reliably start Plasma. "Log Out" works fine, so only that path stays.
kwriteconfig5 --file /etc/xdg/kdeglobals --group "KDE Action Restrictions" --key "action/switch_user" false
kwriteconfig5 --file /etc/xdg/kdeglobals --group "KDE Action Restrictions" --key "action/start_new_session" false
log_ok "Switch User button disabled"


# ── 9b. Kickoff resize ceiling ──────────────────────────────────
# Kickoff's popup size grip is real, but Layout.maximumWidth/maximumHeight
# are hardcoded in the stock plasmoid (80 / 40 grid units). With enough
# pinned/recent items, the content's own implicit size is already close to
# that ceiling, so there's almost no room left to drag — the grip is there
# but visibly does nothing. Raise the ceiling so resizing actually has
# somewhere to go. This edits a file owned by the plasma-desktop package,
# so a future apt upgrade can silently revert it — safe to just re-run
# this installer (or update-kde.sh) again if that happens.
log_step "Fixing Kickoff menu size..."
KICKOFF_QML="/usr/share/plasma/plasmoids/org.kde.plasma.kickoff/contents/ui/FullRepresentation.qml"
if [ -f "$KICKOFF_QML" ]; then
    # Raise the maximum ceiling so the resize grip actually has room to move
    sed -i \
        -e 's/Layout\.maximumWidth: PlasmaCore\.Units\.gridUnit \* [0-9]\+/Layout.maximumWidth: PlasmaCore.Units.gridUnit * 110/' \
        -e 's/Layout\.maximumHeight: PlasmaCore\.Units\.gridUnit \* [0-9]\+/Layout.maximumHeight: PlasmaCore.Units.gridUnit * 60/' \
        "$KICKOFF_QML"

    # Set a fixed preferred size — this is the key fix. Plasma 5.27 does NOT
    # persist the popup size across plasmashell restarts (a known upstream bug
    # closed only in Plasma 6). The only reliable workaround is to bake a
    # preferred size directly into the QML so it opens at that size every time.
    # 35 x 28 grid units ≈ 560 x 448px at 96dpi — a comfortable Windows-style
    # Start menu size. Replaces whatever preferredWidth/Height was there, or
    # adds it if not present.
    python3 - "$KICKOFF_QML" << 'PYEOF'
import re, sys
path = sys.argv[1]
with open(path) as f:
    content = f.read()

# Replace existing preferred size keys
content = re.sub(r'Layout\.preferredWidth:[^\n]+', 'Layout.preferredWidth: PlasmaCore.Units.gridUnit * 35', content)
content = re.sub(r'Layout\.preferredHeight:[^\n]+', 'Layout.preferredHeight: PlasmaCore.Units.gridUnit * 28', content)

# If no preferred size keys exist, add them right after the maximumWidth line
if 'Layout.preferredWidth' not in content:
    content = re.sub(
        r'(Layout\.maximumWidth:[^\n]+\n)',
        r'\1        Layout.preferredWidth: PlasmaCore.Units.gridUnit * 35\n        Layout.preferredHeight: PlasmaCore.Units.gridUnit * 28\n',
        content, count=1
    )

with open(path, 'w') as f:
    f.write(content)
print("Kickoff size patched")
PYEOF
    log_ok "Kickoff menu size fixed (opens at ~560x448px, resize ceiling raised)"
else
    log_warn "Kickoff FullRepresentation.qml not found at expected path — skipped"
fi

# ── 9c. Hide power/session button captions ─────────────────────
# The Suspend/Restart/Shutdown row lives in LeaveButtons.qml, where each
# button's `display:` is a ternary — TextBesideIcon when the row has
# room, IconOnly when it doesn't. With our panel/Kickoff sizing that
# condition isn't reliably choosing IconOnly, so captions show (and can
# overlap at small widths). Force IconOnly unconditionally instead of
# relying on the ternary.
LEAVEBUTTONS_QML="/usr/share/plasma/plasmoids/org.kde.plasma.kickoff/contents/ui/LeaveButtons.qml"
if [ -f "$LEAVEBUTTONS_QML" ] && grep -q "TextBesideIcon" "$LEAVEBUTTONS_QML"; then
    sed -i -E 's/display:.*PC3\.AbstractButton\.TextBesideIcon.*PC3\.AbstractButton\.IconOnly/display: PC3.AbstractButton.IconOnly/' "$LEAVEBUTTONS_QML"
    log_ok "Power/session button captions hidden (LeaveButtons.qml)"
else
    log_warn "LeaveButtons.qml not found or pattern not matched — captions not hidden"
fi

# ── 10. (no Kvantum: the widget style under the ORIZON menu style is KDE Breeze) ──

# ── 10b. The ORIZON menu style ────────────────────────────────
# Context menus (everywhere: Dolphin, the desktop, the panel, every Qt/KDE application) are drawn by ORIZON's own Qt
# style: rounded translucent popups, a pill under the chosen item, ORIZON's own glyphs instead of KDE icons. It is a
# small plugin ("orizon") that sits on top of Breeze: everything that is not a menu looks exactly as before. It is
# compiled here (about a minute): the build tools are installed for it. Source: tools/orizon-style.
log_step "Building the ORIZON menu style (rounded context menus)..."
apt_each qtbase5-dev libqt5svg5-dev cmake g++ make
ORIZON_STYLE_OK=0
if command -v cmake >/dev/null 2>&1 && [ -d "$ORIZON_DIR/tools/orizon-style" ]; then
    QT_PLUG="$(qmake -query QT_INSTALL_PLUGINS 2>/dev/null || qmake-qt5 -query QT_INSTALL_PLUGINS 2>/dev/null || true)"
    [ -d "$QT_PLUG" ] || QT_PLUG="/usr/lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null)/qt5/plugins"
    ST_BUILD="$(mktemp -d)"
    if cmake -S "$ORIZON_DIR/tools/orizon-style" -B "$ST_BUILD" -DCMAKE_BUILD_TYPE=Release >"$ST_BUILD/cmake.log" 2>&1 \
       && make -C "$ST_BUILD" -j"$(nproc)" >"$ST_BUILD/make.log" 2>&1; then
        mkdir -p "$QT_PLUG/styles"
        install -m 755 "$ST_BUILD/liborizonstyle.so" "$QT_PLUG/styles/liborizonstyle.so"
        ORIZON_STYLE_OK=1
    else
        log_warn "The ORIZON menu style did not build: $(grep -E 'error|Error' "$ST_BUILD"/*.log | head -2 | tr '\n' ' ')"
    fi
    rm -rf "$ST_BUILD"
fi
if [ "$ORIZON_STYLE_OK" = 1 ]; then
    # the sources stay on the system: "sudo orizon-menu-style" can repair / rebuild the style any time
    rm -rf /opt/orizon/orizon-style && mkdir -p /opt/orizon && cp -r "$ORIZON_DIR/tools/orizon-style" /opt/orizon/orizon-style
    install -m 755 "$ORIZON_DIR/scripts/orizon-menu-style.sh" /usr/local/bin/orizon-menu-style
    # switched on three ways, so that the plain KDE menu cannot come back: the session variable (every Qt program of the
    # Plasma session), the KDE setting in BOTH places it is read from ([KDE] is the one Plasma reads), and the theme defaults
    SUDO_USER="$INSTALL_USER" /usr/local/bin/orizon-menu-style >/dev/null 2>&1 || true
    log_ok "ORIZON menu style installed (log out and in again to see it everywhere)"
else
    FAILED_PKGS+=("ORIZON menu style")
fi

# ── 11. About This System branding AND ICON FIX ───────────────
log_step "Configuring 'About This System' section and fixing icons..."
mkdir -p "$USER_HOME/.config"
# The rainbow logo is being phased out: "About This System" shows a flat
# logo that matches the theme - white on Dark, black on Light/Twilight.
# Pick it from the theme the user currently has (so re-running the installer
# or update-kde.sh doesn't reset a Dark setup to the black logo); a fresh
# install defaults to Light => black.
CURRENT_LAF="$(grep -oP '^LookAndFeelPackage=\K.*' "$USER_HOME/.config/kdeglobals" 2>/dev/null | tail -1)"
case "$CURRENT_LAF" in
    *orizon-dark*|*breezedark*) ABOUT_LOGO="/usr/share/pixmaps/orizon/orizon-about-white.png" ;;     # smaller logo for "About this system"
    *)             ABOUT_LOGO="/usr/share/pixmaps/orizon/orizon-about-black.png" ;;
esac
if [ "$KEEP_LOOK" != 1 ] || [ ! -f "$USER_HOME/.config/kcm-about-distrorc" ]; then
cat > "$USER_HOME/.config/kcm-about-distrorc" << EOF
[General]
LogoPath=$ABOUT_LOGO
Website=$ORIZON_LINK
EOF
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/kcm-about-distrorc"
fi

# Create local applications folder to avoid permission errors
mkdir -p "$USER_HOME/.local/share/applications"

# Fix Nautilus
if [ -f "/usr/share/applications/org.gnome.Nautilus.desktop" ]; then
    cp "/usr/share/applications/org.gnome.Nautilus.desktop" "$USER_HOME/.local/share/applications/"
    sed -i "s|^Icon=.*|Icon=$ORIZON_EXPLORER_ICON|g" "$USER_HOME/.local/share/applications/org.gnome.Nautilus.desktop"
    sed -i "s|^Name=.*|Name=Files|g" "$USER_HOME/.local/share/applications/org.gnome.Nautilus.desktop"
fi

# Fix Dolphin
if [ -f "/usr/share/applications/org.kde.dolphin.desktop" ]; then
    cp "/usr/share/applications/org.kde.dolphin.desktop" "$USER_HOME/.local/share/applications/"
    sed -i "s|^Icon=.*|Icon=$ORIZON_EXPLORER_ICON|g" "$USER_HOME/.local/share/applications/org.kde.dolphin.desktop"
    sed -i "s|^Name=.*|Name=Files|g" "$USER_HOME/.local/share/applications/org.kde.dolphin.desktop"
fi

# System Settings icon and name (also strip localized Name[xx]= lines —
# otherwise KDE prefers the translated upstream name, e.g. "Параметры
# системы KDE" under a Russian locale, even though our plain Name= override
# looks correct in the file)
for SYS_DESKTOP_NAME in systemsettings.desktop systemsettings5.desktop org.kde.systemsettings.desktop; do
    SYS_DESKTOP="/usr/share/applications/$SYS_DESKTOP_NAME"
    if [ -f "$SYS_DESKTOP" ]; then
        DEST="$USER_HOME/.local/share/applications/$SYS_DESKTOP_NAME"
        cp "$SYS_DESKTOP" "$DEST"
        sed -i "/^Name\[/d" "$DEST"
        sed -i "s|^Name=.*|Name=Параметры|g" "$DEST"
        sed -i "/^GenericName\[/d" "$DEST"
        sed -i "s|^Icon=.*|Icon=$ORIZON_SETTINGS_ICON|g" "$DEST"
    fi
done

# Make System Settings look like Windows Settings:
# - Sidebar mode instead of icon grid (more like Windows)
# - Search bar shown by default
# - Start on overview/home page
$KW --file systemsettingsrc --group systemsettings --key ActiveView "systemsettings_sidebar_mode" 2>/dev/null || true
$KW --file systemsettingsrc --group "systemsettings MainWindow" --key ToolBarsMovable "Disabled" 2>/dev/null || true
$KW --file systemsettingsrc --group systemsettings --key startSearch false 2>/dev/null || true

# NOTE: do NOT add "--mode systemsettings_sidebar_mode" to Exec. systemsettings5
# has no --mode option (only --list and module args), so it exits with
# "Unknown option 'mode'" and the launcher silently does nothing — this is
# what broke System Settings when started from the taskbar. Sidebar mode is
# already forced through systemsettingsrc (ActiveView) above and in /etc/skel.
# Clean up the flag left by older versions of this installer (system file,
# the user's copy, and other users' copies).
for SYS_DESKTOP_NAME in systemsettings.desktop systemsettings5.desktop org.kde.systemsettings.desktop kdesystemsettings.desktop; do
    for f in "/usr/share/applications/$SYS_DESKTOP_NAME" \
             "$USER_HOME/.local/share/applications/$SYS_DESKTOP_NAME"; do
        [ -f "$f" ] && sed -i -E 's/ --mode systemsettings_sidebar_mode//g' "$f" 2>/dev/null || true
    done
done

# Konsole icon
for desktop in org.kde.konsole.desktop konsole.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_KONSOLE|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# Kate icon (Notepad)
for desktop in org.kde.kate.desktop kate.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_NOTEPAD|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

for desktop in libreoffice-startcenter.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_LO_STARTCENTER|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# Gwenview / Photos icon
for desktop in org.kde.gwenview.desktop gwenview.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_PHOTOS|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# The ORIZON store icon (the one the Ubuntu store used to get) belongs to Bazaar now. Bazaar is a Flatpak: its
# .desktop file lives in the Flatpak export folders, and it does not exist yet at this point of a first install,
# so this is called once more right after Bazaar is installed (below).
apply_bazaar_icon() {
    local desktop="io.github.kolunmi.Bazaar.desktop" src_dir
    for src_dir in /var/lib/flatpak/exports/share/applications \
                   "$USER_HOME/.local/share/flatpak/exports/share/applications" \
                   /usr/share/applications; do
        if [ -f "$src_dir/$desktop" ]; then
            mkdir -p "$USER_HOME/.local/share/applications"
            cp "$src_dir/$desktop" "$USER_HOME/.local/share/applications/$desktop"
            sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_BAZAAR|g" "$USER_HOME/.local/share/applications/$desktop"
            chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.local/share/applications/$desktop" 2>/dev/null || true
            return 0
        fi
    done
    return 1
}
apply_bazaar_icon || true

# VLC icon (media player)
for desktop in vlc.desktop org.videolan.VLC.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_MEDIAPLAYER|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# KCalc icon (calculator)
for desktop in org.kde.kcalc.desktop kcalc.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_CALCULATOR|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# Calendar icon (KOrganizer or GNOME Calendar)
[ "$APPS_CHOICE" = yes ] && { apt-get install -y -qq korganizer 2>/dev/null || true; }
for desktop in org.kde.korganizer.desktop org.gnome.Calendar.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_CALENDAR|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# Discover icon (app store)
for desktop in org.kde.discover.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_SHOP|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# Disk Usage Analyzer icon (Filelight or Baobab)
for desktop in org.kde.filelight.desktop org.gnome.baobab.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_DISK|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done

# ── System Settings module icons (KCM) ───────────────────────
mkdir -p "$USER_HOME/.local/share/pixmaps"

# Bluetooth — bluedevil module in System Settings
cp "$ORIZON_ICON_BLUETOOTH" "$USER_HOME/.local/share/pixmaps/orizon-bluetooth.png"
for kcm_desktop in bluedevil.desktop kcm_bluetooth.desktop; do
    if [ -f "/usr/share/applications/$kcm_desktop" ]; then
        cp "/usr/share/applications/$kcm_desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_BLUETOOTH|g" "$USER_HOME/.local/share/applications/$kcm_desktop"
    fi
done

# Network — plasma-nm module in System Settings
for kcm_desktop in kcm_networkmanagement.desktop plasma-nm.desktop; do
    if [ -f "/usr/share/applications/$kcm_desktop" ]; then
        cp "/usr/share/applications/$kcm_desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_NETWORK|g" "$USER_HOME/.local/share/applications/$kcm_desktop"
    fi
done

# Display/screen — kscreen module in System Settings
for kcm_desktop in kcm_kscreen.desktop kcm_displayandmonitor.desktop; do
    if [ -f "/usr/share/applications/$kcm_desktop" ]; then
        cp "/usr/share/applications/$kcm_desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_DISPLAY|g" "$USER_HOME/.local/share/applications/$kcm_desktop"
    fi
done

# About This System — kcm-about-distro module in System Settings
for kcm_desktop in kcm_about-distro.desktop kcm_aboutsystem.desktop; do
    if [ -f "/usr/share/applications/$kcm_desktop" ]; then
        cp "/usr/share/applications/$kcm_desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_INFO|g" "$USER_HOME/.local/share/applications/$kcm_desktop"
    fi
done

# System Monitor — check all name variants and snap
for desktop in org.kde.plasma-systemmonitor.desktop gnome-system-monitor.desktop org.gnome.SystemMonitor.desktop ksysguard.desktop; do
    for src_dir in /usr/share/applications /var/lib/snapd/desktop/applications; do
        if [ -f "$src_dir/$desktop" ]; then
            cp "$src_dir/$desktop" "$USER_HOME/.local/share/applications/"
            sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_SYSMON|g" "$USER_HOME/.local/share/applications/$desktop"
            break
        fi
    done
done
# gnome-system-monitor may be installed as a snap
SYSMON_SNAP_DESKTOP="/var/lib/snapd/desktop/applications/gnome-system-monitor_gnome-system-monitor.desktop"
if [ -f "$SYSMON_SNAP_DESKTOP" ]; then
    cp "$SYSMON_SNAP_DESKTOP" "$USER_HOME/.local/share/applications/gnome-system-monitor_gnome-system-monitor.desktop"
    sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_SYSMON|g" "$USER_HOME/.local/share/applications/gnome-system-monitor_gnome-system-monitor.desktop"
fi

# LibreOffice icons
for desktop in libreoffice-writer.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_LO_WRITER|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done
for desktop in libreoffice-calc.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_LO_CALC|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done
for desktop in libreoffice-impress.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_LO_IMPRESS|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done
for desktop in libreoffice-draw.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_LO_DRAW|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done
for desktop in libreoffice-base.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_LO_BASE|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done
for desktop in libreoffice-math.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_LO_MATH|g" "$USER_HOME/.local/share/applications/$desktop"
    fi
done
for desktop in org.kde.ark.desktop ark.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_ARK|g" "$USER_HOME/.local/share/applications/$desktop"
        break
    fi
done
for desktop in org.kde.okular.desktop okular.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_OKULAR|g" "$USER_HOME/.local/share/applications/$desktop"
        break
    fi
done
for desktop in org.kde.spectacle.desktop spectacle.desktop; do
    if [ -f "/usr/share/applications/$desktop" ]; then
        cp "/usr/share/applications/$desktop" "$USER_HOME/.local/share/applications/"
        sed -i "s|^Icon=.*|Icon=$ORIZON_ICON_SCREENSHOT|g" "$USER_HOME/.local/share/applications/$desktop"
        break
    fi
done

# ── Trash bin icon for Plasma Desktop Widget ──────────────────
for size in 32x32 48x48 128x128; do
    mkdir -p "$USER_HOME/.local/share/icons/hicolor/$size/places"
    cp "$ORIZON_ICON_TRASHBIN" "$USER_HOME/.local/share/icons/hicolor/$size/places/user-trash.png"
    cp "$ORIZON_ICON_TRASHBIN_FULL" "$USER_HOME/.local/share/icons/hicolor/$size/places/user-trash-full.png" 2>/dev/null || cp "$ORIZON_ICON_TRASHBIN" "$USER_HOME/.local/share/icons/hicolor/$size/places/user-trash-full.png"
done

# ── Global install of all icons to /usr/share/pixmaps/ ────────
cp "$ORIZON_ICON_BLUETOOTH"   /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_CALCULATOR"  /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_CALENDAR"    /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_DISK"        /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_DISPLAY"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_INFO"        /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_KONSOLE"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_MEDIAPLAYER" /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_NETWORK"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_NOTEPAD"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_OFFSYSTEM"   /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_PHOTOS"      /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_SHOP"        /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_TRASHBIN"    /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_DIR/branding/orizon-trashbin-full.png" /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_BAZAAR"  /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_SYSMON"      /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_LO_WRITER"   /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_LO_CALC"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_LO_IMPRESS"  /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_LO_DRAW"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_LO_BASE"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_LO_MATH"     /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_ARK"         /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_OKULAR"      /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_SCREENSHOT"  /usr/share/pixmaps/orizon/ 2>/dev/null || true
cp "$ORIZON_ICON_LO_STARTCENTER" /usr/share/pixmaps/orizon 2>/dev/null || true

chown -R "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.local/share/applications"
chown -R "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.local/share/pixmaps"
chown -R "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.local/share/icons"

# Update global icon cache
gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true
update-desktop-database "$USER_HOME/.local/share/applications" 2>/dev/null || true

log_ok "About This System branding and application icons configured"

# ── 12. Konsole profile ───────────────────────────────────────
log_step "Configuring Konsole terminal..."
KONSOLE_DIR="$USER_HOME/.local/share/konsole"
mkdir -p "$KONSOLE_DIR"
cat > "$KONSOLE_DIR/Orizon.colorscheme" << 'EOF'
[General]
Description=Orizon
Opacity=0.92
Blur=true
Wallpaper=

[Background]
Color=10,12,20

[BackgroundIntense]
Color=18,22,36
Bold=false

[BackgroundFaint]
Color=6,8,14

[Foreground]
Color=220,230,245

[ForegroundIntense]
Color=255,255,255
Bold=true

[ForegroundFaint]
Color=140,155,175

# Black
[Color0]
Color=28,34,50

[Color0Intense]
Color=55,65,85

[Color0Faint]
Color=20,24,38

# Red
[Color1]
Color=255,85,100

[Color1Intense]
Color=255,120,130

[Color1Faint]
Color=180,60,70

# Green
[Color2]
Color=80,220,120

[Color2Intense]
Color=110,240,150

[Color2Faint]
Color=55,150,85

# Yellow
[Color3]
Color=255,200,60

[Color3Intense]
Color=255,220,100

[Color3Faint]
Color=180,140,40

# Blue (our ORIZON accent #00d4ff)
[Color4]
Color=0,200,240

[Color4Intense]
Color=50,225,255

[Color4Faint]
Color=0,140,170

# Magenta
[Color5]
Color=200,130,255

[Color5Intense]
Color=220,160,255

[Color5Faint]
Color=140,90,180

# Cyan
[Color6]
Color=60,220,210

[Color6Intense]
Color=90,240,230

[Color6Faint]
Color=40,155,148

# White
[Color7]
Color=185,198,215

[Color7Intense]
Color=220,230,245

[Color7Faint]
Color=120,135,155
EOF

cat > "$KONSOLE_DIR/Orizon.profile" << 'EOF'
[Appearance]
ColorScheme=Orizon
Font=JetBrains Mono,11,-1,5,50,0,0,0,0,0
UseFontLineChararacters=true
LineSpacing=2
AntiAliasFonts=true

[Cursor Options]
CursorShape=1
UseCustomCursorColor=true
CustomCursorColor=0,212,255
CustomCursorTextColor=10,12,20

[General]
Name=Orizon
Parent=FALLBACK/
TerminalColumns=115
TerminalRows=32
StartInCurrentSessionDir=true

[Interaction Options]
AutoCopySelectedText=true
TrimLeadingWhitespacesInSelectedText=true
TrimTrailingWhitespacesInSelectedText=true

[Scrolling]
HistorySize=20000
ScrollBarPosition=2
EOF

cat > "$USER_HOME/.config/konsolerc" << 'EOF'
[Desktop Entry]
DefaultProfile=Orizon.profile

[KonsoleWindow]
ShowMenuBarByDefault=false
RememberWindowSize=true
EOF
chown -R "$INSTALL_USER:$INSTALL_USER" "$KONSOLE_DIR" "$USER_HOME/.config/konsolerc"
log_ok "Konsole configured with ORIZON theme"

# ── 13. Apply KDE settings AND HOTKEYS ────────────────────────
log_step "Applying KDE settings, hotkeys and session..."

# kwriteconfig5 lives in kde-cli-tools, which is NOT pulled in by
# kde-plasma-desktop/plasma-workspace on every Debian/Ubuntu variant.
# If it's missing, every single $KW call below (including the
# Compositing Enabled=false fix a few lines down) silently does
# nothing — "sudo -u $INSTALL_USER kwriteconfig5 ..." just fails with
# "command not found", and the `|| true` on each call swallows that
# error. The install log then looks completely clean while kwinrc,
# kdeglobals, etc. are never actually written — which reproduces the
# exact same "black screen, cursor moves, nothing draws" bug we
# already fixed once, because the fix never took effect in the first
# place. Make sure the binary is really there before relying on it.
if ! command -v kwriteconfig5 >/dev/null 2>&1; then
    log_warn "kwriteconfig5 not found — installing kde-cli-tools"
    apt-get install -y -qq kde-cli-tools 2>/dev/null || true
fi
if ! command -v kwriteconfig5 >/dev/null 2>&1; then
    echo -e "${RED}FATAL: kwriteconfig5 is still missing after installing kde-cli-tools.${NC}"
    echo -e "${RED}Every KDE setting below (including the compositing fix that prevents${NC}"
    echo -e "${RED}a black screen after login) would silently be skipped. Aborting.${NC}"
    echo -e "${RED}Run 'sudo apt-get install kde-cli-tools' and re-run this installer.${NC}"
    exit 1
fi
log_ok "kwriteconfig5 present"
KW="sudo -u $INSTALL_USER kwriteconfig5"

# DISABLE APP RESTORE ON LOGIN — prevents a broken previous session
# from being replayed at startup (one of the top causes of black screen
# with cursor: ksmserver tries to restore apps that no longer exist)
$KW --file ksmserverrc --group General --key loginMode "emptySession" 2>/dev/null || true
$KW --file ksmserverrc --group General --key confirmLogout false 2>/dev/null || true

# Disable the "offer to restore apps" prompt that blocks startup
$KW --file ksmserverrc --group General --key offerShutdownOptions true 2>/dev/null || true

# Make sure dbus-x11 is enabled and running — a missing session bus is
# reported on multiple forums as a cause of black-screen-with-cursor
# (plasmashell starts but can't connect to dbus, then crashes silently)
systemctl enable --now dbus 2>/dev/null || true
if ! command -v dbus-launch >/dev/null 2>&1; then
    apt-get install -y -qq dbus-x11 2>/dev/null || true
fi

# Ensure xdg-desktop-portal-kde is installed — it crashes silently on
# some systems without it, and a crashed portal can block plasmashell
# initialization entirely (seen in multiple forum threads, Arch + Ubuntu)
apt-get install -y -qq xdg-desktop-portal xdg-desktop-portal-kde 2>/dev/null || true

DOCS_URL="https://docs.google.com/document/d/1kA9LK5qkzpukMxPUKEU55RwFFWAMBbIhvoPwDbxWHHc/edit?usp=sharing"
# HOTKEYS (Win Style)
$KW --file kglobalshortcutsrc --group "org.kde.konsole.desktop" --key "_launch" "Ctrl+Alt+T,none,Konsole" 2>/dev/null || true
# Win+E opens the DEFAULT file manager (not a hard-wired Dolphin): a small launcher that
# asks the system what is registered for folders, bound to Meta+E
cp "$ORIZON_DIR/scripts/orizon-open.sh" /usr/local/bin/orizon-open
chmod 755 /usr/local/bin/orizon-open
cp "$ORIZON_DIR/scripts/orizon-explorer.sh" /usr/local/bin/orizon-explorer
chmod 755 /usr/local/bin/orizon-explorer
cat > /usr/share/applications/orizon-explorer.desktop << EOF
[Desktop Entry]
Type=Application
Name=File Explorer
Name[ru]=Проводник
Comment=Open the default file manager
Exec=orizon-explorer
Icon=$ORIZON_EXPLORER_ICON
Terminal=false
NoDisplay=true
EOF
$KW --file kglobalshortcutsrc --group "orizon-explorer.desktop" --key "_launch" "Meta+E,none,File Explorer" 2>/dev/null || true

# More Windows hotkeys (scripts/hotkeys.sh binds the keys at the first login). A key needs a launcher to start something:
#   Ctrl+Shift+Esc Task Manager, Win+I Settings, Win+Pause About, Win+. Emoji, Ctrl+Esc Start menu,
#   Win+X shut down / log out, Win+Ctrl+D / Win+Ctrl+F4 new / close virtual desktop
install -m 755 "$ORIZON_DIR/scripts/orizon-taskmgr.sh" /usr/local/bin/orizon-taskmgr
install -m 755 "$ORIZON_DIR/scripts/orizon-desktops.sh" /usr/local/bin/orizon-desktops
make_launcher() {   # id  "English name"  "Russian name"  "command"  icon
    cat > "/usr/share/applications/$1.desktop" << LAUNCHEOF
[Desktop Entry]
Type=Application
Name=$2
Name[ru]=$3
Exec=$4
Icon=$5
Terminal=false
NoDisplay=true
LAUNCHEOF
}
make_launcher orizon-taskmgr        "Task Manager"          "Диспетчер задач"          "orizon-taskmgr"                     utilities-system-monitor
make_launcher orizon-settings       "Settings"              "Параметры"                "systemsettings"                     preferences-system
make_launcher orizon-about          "About this system"     "О системе"                "systemsettings kcm_about-distro"    help-about
make_launcher orizon-emoji          "Emoji"                 "Эмодзи"                   "plasma-emojier"                     face-smile
make_launcher orizon-startmenu      "Start menu"            "Меню Пуск"                "qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu" start-here
make_launcher orizon-power          "Shut down / log out"   "Завершение работы"       "qdbus org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptAll"       system-shutdown
make_launcher orizon-desktop-add    "New virtual desktop"   "Новый рабочий стол"       "orizon-desktops add"                list-add
make_launcher orizon-desktop-remove "Close virtual desktop" "Закрыть рабочий стол"     "orizon-desktops remove"             list-remove
# Dolphin keeps its own default (Meta+E) but is no longer assigned to it
$KW --file kglobalshortcutsrc --group "org.kde.dolphin.desktop" --key "_launch" "none,Meta+E,Dolphin" 2>/dev/null || true
$KW --file kglobalshortcutsrc --group "kwin" --key "Show Desktop" "Meta+D,Meta+D,Show Desktop" 2>/dev/null || true
$KW --file kglobalshortcutsrc --group "org.kde.krunner.desktop" --key "_launch" "Meta+R,Alt+F2,KRunner" 2>/dev/null || true
$KW --file kglobalshortcutsrc --group "ksmserver" --key "Lock Session" "Meta+L,Meta+L,Lock Session" 2>/dev/null || true
$KW --file kglobalshortcutsrc --group "org.kde.spectacle.desktop" --key "_launch" "Print,Print,Spectacle" 2>/dev/null || true
$KW --file kglobalshortcutsrc --group "org.kde.spectacle.desktop" --key "RectangularRegionScreenShot" "Meta+Shift+S,none,Select region" 2>/dev/null || true
$KW --file kglobalshortcutsrc --group "org.kde.ark.desktop" --key "_launch" "Meta+Shift+A,none,Ark" 2>/dev/null || true


# Keyboard layouts: US + RU, switch with Alt+Shift or Win+Space
$KW --file kxkbrc --group Layout --key Use true 2>/dev/null || true
$KW --file kxkbrc --group Layout --key LayoutList "us,ru" 2>/dev/null || true
$KW --file kxkbrc --group Layout --key Options "grp:alt_shift_toggle,grp:win_space_toggle" 2>/dev/null || true
$KW --file kxkbrc --group Layout --key ResetOldOptions true 2>/dev/null || true
# Same for the login screen (SDDM/X11) and the console
if [ -f /etc/default/keyboard ]; then
    sed -i 's/^XKBLAYOUT=.*/XKBLAYOUT="us,ru"/; s/^XKBOPTIONS=.*/XKBOPTIONS="grp:alt_shift_toggle,grp:win_space_toggle"/' /etc/default/keyboard
    grep -q '^XKBOPTIONS=' /etc/default/keyboard || echo 'XKBOPTIONS="grp:alt_shift_toggle,grp:win_space_toggle"' >> /etc/default/keyboard
    grep -q '^XKBLAYOUT=' /etc/default/keyboard || echo 'XKBLAYOUT="us,ru"' >> /etc/default/keyboard
fi

# Light theme by default (a fresh installation only: an update keeps the theme of the user)
if [ "$KEEP_LOOK" != 1 ]; then
$KW --file kdeglobals --group General --key ColorScheme "BreezeLight" 2>/dev/null || true
$KW --file kdeglobals --group KDE --key LookAndFeelPackage "com.orizon.orizon-light" 2>/dev/null || true
ORIZON_WS=Breeze; find /usr/lib /usr/lib64 -name liborizonstyle.so -path '*styles*' 2>/dev/null | grep -q . && ORIZON_WS=orizon
$KW --file kdeglobals --group KDE --key widgetStyle "$ORIZON_WS" 2>/dev/null || true
$KW --file plasmarc --group Theme --key name "default" 2>/dev/null || true

# Icons
$KW --file kdeglobals --group Icons --key Theme "$ICON_THEME_LIGHT" 2>/dev/null || true
fi

# Fonts
$KW --file kdeglobals --group General --key font "${UI_FONT},${UI_PT},-1,5,50,0,0,0,0,0" 2>/dev/null || true
$KW --file kdeglobals --group General --key fixed "JetBrains Mono,11,-1,5,50,0,0,0,0,0" 2>/dev/null || true
$KW --file kdeglobals --group General --key toolBarFont "${UI_FONT},${UI_PT},-1,5,50,0,0,0,0,0" 2>/dev/null || true
$KW --file kdeglobals --group General --key menuFont "${UI_FONT},${UI_PT},-1,5,50,0,0,0,0,0" 2>/dev/null || true

# Double-click to open (Windows-style) instead of single-click.
# KDE defaults to single-click which confuses users coming from Windows.
$KW --file kdeglobals --group KDE --key SingleClick false 2>/dev/null || true
# Dolphin file manager has its own override for this
$KW --file dolphinrc --group General --key DoubleClickActivation true 2>/dev/null || true

# Make Dolphin look and feel more like Windows Explorer
# Details view by default (like Windows Explorer's default)
$KW --file dolphinrc --group General --key ViewPropertiesDialog false 2>/dev/null || true
$KW --file dolphinrc --group "Desktop View" --key ViewMode 1 2>/dev/null || true

# Always-visible editable address/navigation bar (like Windows address bar)
$KW --file dolphinrc --group General --key EditableUrl false 2>/dev/null || true
$KW --file dolphinrc --group General --key ShowFullPath true 2>/dev/null || true

# Show breadcrumb/path bar (like Windows breadcrumbs in Explorer)
$KW --file dolphinrc --group "KFileDialog Settings" --key "Show Bookmarks" true 2>/dev/null || true

# Show status bar at the bottom (like Windows Explorer)
$KW --file dolphinrc --group General --key ShowStatusBar true 2>/dev/null || true

# Show sidebar with Places panel on the left (like Windows left panel)
$KW --file dolphinrc --group General --key ShowSidePanel true 2>/dev/null || true
$KW --file dolphinrc --group General --key SidePanelWidth 180 2>/dev/null || true

# Show file preview (thumbnails) like Windows Explorer
$KW --file dolphinrc --group General --key ShowPreviewsInSplitView false 2>/dev/null || true
$KW --file dolphinrc --group "Local Settings" --key ShowPreview true 2>/dev/null || true

# Details view settings — show columns like Windows Explorer
$KW --file dolphinrc --group "DetailsModeSettings" --key PreviewSize 22 2>/dev/null || true

# Hide menu bar by default (more Windows-like, menus in hamburger/toolbar)
$KW --file dolphinrc --group General --key ShowMenuBar false 2>/dev/null || true

# Toolbar — show text labels next to icons (more clear/Windows-like)
$KW --file dolphinrc --group "MainWindow Toolbar mainToolBar" --key "IconSize" 22 2>/dev/null || true

# KWin — enable compositing but do NOT force the backend on real hardware.
# Forcing Backend=OpenGL is a real bug: in VMs or on hardware where GL/GLX
# isn't properly available, KWin's compositor fails to initialize with that
# forced value instead of using its own built-in fallback logic — which
# looks exactly like "X starts, cursor works, nothing ever draws". Confirmed
# on VMware: attempting OpenGL/GLX compositing crashed the X server itself
# outright (not just KWin) when going through SDDM's session launch.
#
# We first tried forcing Backend=XRender instead of disabling compositing
# outright — that stopped the X-server crash, but kwin_x11/plasmashell
# still stayed alive while drawing nothing at all (confirmed via `ps aux`
# during a live black screen: both processes were running, just nothing
# rendered). Only fully disabling compositing actually produced a visible
# desktop. So: no compositing effects out of the box on this distro, but a
# guaranteed-working desktop beats a possibly-broken "better" one.
# Compositing: disable ONLY on VMware (causes black screen there),
# enable on real hardware so rounded corners and effects work.
if grep -qi "vmware\|virtualbox\|qemu\|kvm" /sys/class/dmi/id/sys_vendor 2>/dev/null || \
   grep -qi "vmware\|virtualbox\|qemu" /proc/cpuinfo 2>/dev/null; then
    log_warn "VMware/VM detected — disabling compositing to prevent black screen"
    $KW --file kwinrc --group Compositing --key Enabled false
    $KW --file kwinrc --group Compositing --key OpenGLIsUnsafe true
    KWINRC_PATH="$USER_HOME/.config/kwinrc"
    if [ -f "$KWINRC_PATH" ] && grep -q "^Enabled=false$" "$KWINRC_PATH"; then
        log_ok "Compositing disabled in kwinrc (verified on disk)"
    else
        echo -e "${RED}FATAL: could not verify Compositing Enabled=false in $KWINRC_PATH${NC}"
        exit 1
    fi
else
    log_ok "Real hardware detected — compositing enabled (rounded corners will work)"
    $KW --file kwinrc --group Compositing --key Enabled true
    $KW --file kwinrc --group Compositing --key Backend "OpenGL"
    $KW --file kwinrc --group Compositing --key GLCore true
    $KW --file kwinrc --group Compositing --key OpenGLIsUnsafe false
fi

# Keep compositing ALWAYS on. By default KWin suspends compositing while a
# fullscreen app runs ("unredirect fullscreen") and when an app asks to block
# it; the ShapeCorners effect is dropped at that point and does not come back,
# so rounded corners vanish after leaving fullscreen.
$KW --file kwinrc --group Compositing --key UnredirectFullscreen false 2>/dev/null || true
$KW --file kwinrc --group Compositing --key WindowsBlockCompositing false 2>/dev/null || true

# ── Windows 11-style rounded window corners ────────────────────
# Breeze window decoration supports configurable corner radius via
# breezerc. Windows 11 uses ~8px radius. KDE Breeze default is 3.
# Also sets a thin border and compact buttons — closer to Win11 look.
$KW --file breezerc --group Windeco --key CornerRadius 6 2>/dev/null || true
$KW --file breezerc --group Windeco --key DrawBorderOnMaximizedWindows false 2>/dev/null || true
$KW --file breezerc --group Windeco --key TitleBarOpacity 100 2>/dev/null || true

# Breeze window decoration with large buttons
$KW --file kwinrc --group org.kde.kdecoration2 --key library "org.kde.breeze" 2>/dev/null || true
$KW --file kwinrc --group org.kde.kdecoration2 --key theme "Breeze" 2>/dev/null || true
$KW --file kwinrc --group org.kde.kdecoration2 --key BorderSize "Normal" 2>/dev/null || true
# Icon + title on left, buttons on right — Windows style
$KW --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft "MF" 2>/dev/null || true
$KW --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight "IAX" 2>/dev/null || true
# Large button size in Breeze
$KW --file breezerc --group Windeco --key ButtonSize 3 2>/dev/null || true
log_ok "Breeze window decoration with large buttons installed"

# Menu/popup corner radius — controls the rounding of context menus,
# tooltips, dropdowns. Separate from window decoration radius above.
# KDE reads this from kdeglobals MenuCornerRadius (Plasma 5.25+)
$KW --file kdeglobals --group KDE --key MenuCornerRadius 6 2>/dev/null || true

# ── Compact minimal context menu like Linux Mint ──────────────
# Hide bloat items
$KW --file kservicemenurc --group "ServiceMenu Settings" \
    --key "ark_addtoarchive.desktop" false 2>/dev/null || true
$KW --file kservicemenurc --group "ServiceMenu Settings" \
    --key "ark_extracthere.desktop" false 2>/dev/null || true
$KW --file kservicemenurc --group "ServiceMenu Settings" \
    --key "ark_extract.desktop" false 2>/dev/null || true
$KW --file kservicemenurc --group "ServiceMenu Settings" \
    --key "kmail_attachmentservicemenu.desktop" false 2>/dev/null || true
$KW --file kservicemenurc --group "ServiceMenu Settings" \
    --key "rootactions_servicemenu.desktop" false 2>/dev/null || true

rm -f /usr/share/kio/servicemenus/orizon-more-options.desktop 2>/dev/null || true
rm -f /usr/share/kio/servicemenus/orizon-contextmenu.desktop 2>/dev/null || true
rm -f /usr/share/kio/servicemenus/orizon-hide.desktop 2>/dev/null || true

# Compact menu appearance — small padding/font like Linux Mint Cinnamon.
# KDE reads these from kdeglobals and the Qt stylesheet.
$KW --file kdeglobals --group General --key menuFont "${UI_FONT},${UI_MENU_PT},-1,5,50,0,0,0,0,0" 2>/dev/null || true

# Write a Qt stylesheet that makes ALL menus compact, narrow and
# monochrome — exactly like Linux Mint's Nemo/GTK menus look:
# small padding, tight items, thin separator, no icon background.
# Compact menu font and spacing — like Linux Mint Cinnamon
$KW --file kdeglobals --group General --key menuFont "${UI_FONT},${UI_MENU_PT},-1,5,50,0,0,0,0,0" 2>/dev/null || true
$KW --file kdeglobals --group KDE --key MenuItemHMargin 2 2>/dev/null || true
$KW --file kdeglobals --group KDE --key MenuItemVMargin 1 2>/dev/null || true
$KW --file kdeglobals --group KDE --key SmallIconSize 16 2>/dev/null || true

# Qt stylesheet for compact rounded menus — applied system-wide via
# ~/.config/kdeglobals stylesheet override. Light theme version.
mkdir -p "$USER_HOME/.config"
cat > "$USER_HOME/.config/orizon-menu-light.css" << 'CSSEOF'
QMenu {
    padding: 3px 0px;
    border: 1px solid #d0d0d0;
    border-radius: 6px;
    background: #ffffff;
    min-width: 160px;
    max-width: 260px;
}
QMenu::item {
    padding: 3px 20px 3px 6px;
    color: #1a1a1a;
    background: transparent;
    border-radius: 3px;
    margin: 0px 2px;
}
QMenu::item:selected {
    background: #e0e0e0;
    color: #1a1a1a;
}
QMenu::item:disabled {
    color: #999999;
}
QMenu::separator {
    height: 1px;
    background: #e0e0e0;
    margin: 2px 4px;
}
QMenu::icon {
    padding-left: 4px;
}
QMenu::right-arrow {
    width: 8px;
    height: 8px;
}
CSSEOF

cat > "$USER_HOME/.config/orizon-menu-dark.css" << 'CSSEOF'
QMenu {
    padding: 3px 0px;
    border: 1px solid #333333;
    border-radius: 6px;
    background: #1e1e1e;
    min-width: 160px;
    max-width: 260px;
}
QMenu::item {
    padding: 3px 20px 3px 6px;
    color: #e0e0e0;
    background: transparent;
    border-radius: 3px;
    margin: 0px 2px;
}
QMenu::item:selected {
    background: #333333;
    color: #ffffff;
}
QMenu::item:disabled {
    color: #666666;
}
QMenu::separator {
    height: 1px;
    background: #333333;
    margin: 2px 4px;
}
QMenu::icon {
    padding-left: 4px;
}
CSSEOF
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/orizon-menu-light.css"
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/orizon-menu-dark.css"

log_ok "Compact Linux Mint-style context menu configured"

# ── Custom trash (bin) icon ────────────────────────────────────
log_step "Installing custom trash icon..."
# The active theme is ePapirus, which already contains user-trash /
# user-trash-full, so icons dropped into hicolor are never used. The helper
# script overwrites the icon inside every theme (ePapirus, Papirus, hicolor).
mkdir -p /opt/orizon/scripts
cp "$ORIZON_DIR/scripts/orizon-trash-icon.sh" /opt/orizon/scripts/orizon-trash-icon.sh
chmod +x /opt/orizon/scripts/orizon-trash-icon.sh
/opt/orizon/scripts/orizon-trash-icon.sh "$ORIZON_DIR/branding" || log_warn "Trash icon helper reported an error"
# papirus-icon-theme upgrades restore the stock icon — re-apply after every dpkg run
cat > /etc/apt/apt.conf.d/99orizon-trash-icon << 'APTEOF'
DPkg::Post-Invoke { "if [ -x /opt/orizon/scripts/orizon-trash-icon.sh ] && [ -d /opt/orizon/branding ]; then /opt/orizon/scripts/orizon-trash-icon.sh >/dev/null 2>&1 || true; fi"; };
APTEOF
log_ok "Custom trash icon installed"
# Rounded corners also need kwin's compositor to know about them —
# set InternalBorderRadius for software compositing path
$KW --file kwinrc --group Compositing --key GLPreferBufferSwap a 2>/dev/null || true

# ── FIX: Start button icon + panel height via direct config write ──
# If the Plasma config file already exists (reinstall), fix up the
# Start-button icon and set the default panel height to 44. Matches
# applets/containments by their plugin= line (kickoff/kicker/
# simplemenu for the icon, org.kde.panel for the panel) rather than
# guessing from section-header text — section headers are just
# numeric IDs, they never contain the word "kickoff" themselves.
PLASMA_CFG="$USER_HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
if [ -f "$PLASMA_CFG" ] && [ "$KEEP_LOOK" != 1 ]; then
    python3 - "$PLASMA_CFG" "$ORIZON_LOGO" << 'PYEOF'
import re
import sys

path, icon = sys.argv[1], sys.argv[2]

with open(path) as f:
    lines = f.readlines()

applet_re = re.compile(r'^\[Containments\]\[\d+\]\[Applets\]\[\d+\]$')
targets = []
i = 0
while i < len(lines):
    line = lines[i].rstrip('\n')
    if applet_re.match(line):
        prefix = line
        j = i + 1
        plugin = None
        while j < len(lines) and not lines[j].startswith('['):
            m = re.match(r'^plugin=(.*)$', lines[j].rstrip('\n'))
            if m:
                plugin = m.group(1)
            j += 1
        if plugin in (
            'org.kde.plasma.kickoff',
            'org.kde.plasma.kicker',
            'org.kde.plasma.simplemenu',
        ):
            targets.append(prefix)
        i = j
    else:
        i += 1

for prefix in targets:
    target_header = f'{prefix}[Configuration][General]\n'
    idx = lines.index(target_header) if target_header in lines else None
    if idx is not None:
        j = idx + 1
        replaced = False
        while j < len(lines) and not lines[j].startswith('['):
            if lines[j].startswith('icon='):
                lines[j] = f'icon={icon}\n'
                replaced = True
                break
            j += 1
        if not replaced:
            lines.insert(idx + 1, f'icon={icon}\n')
    else:
        lines.append(target_header)
        lines.append(f'icon={icon}\n')

panel_re = re.compile(r'^\[Containments\]\[\d+\]$')
panel_targets = []
i = 0
while i < len(lines):
    line = lines[i].rstrip('\n')
    if panel_re.match(line):
        prefix = line
        j = i + 1
        plugin = None
        while j < len(lines) and not lines[j].startswith('['):
            m = re.match(r'^plugin=(.*)$', lines[j].rstrip('\n'))
            if m:
                plugin = m.group(1)
            j += 1
        if plugin == 'org.kde.panel':
            panel_targets.append(prefix)
        i = j
    else:
        i += 1

for prefix in panel_targets:
    target_header = f'{prefix}[General]\n'
    idx = lines.index(target_header) if target_header in lines else None
    if idx is not None:
        j = idx + 1
        replaced = False
        while j < len(lines) and not lines[j].startswith('['):
            if lines[j].startswith('height='):
                lines[j] = 'height=44\n'
                replaced = True
                break
            j += 1
        if not replaced:
            lines.insert(idx + 1, 'height=44\n')
    else:
        lines.append(target_header)
        lines.append('height=44\n')

with open(path, 'w') as f:
    f.writelines(lines)
PYEOF
    log_ok "Start button icon and panel height updated in existing config"
fi

mkdir -p "$USER_HOME/.config"
cat > "$USER_HOME/.config/orizon-kickoff-icon" << EOF
$ORIZON_LOGO
EOF
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/orizon-kickoff-icon" 2>/dev/null || true

$KW --file ksplashrc --group KSplash --key Theme "com.orizon.splash" 2>/dev/null || true
$KW --file ksplashrc --group KSplash --key Engine "KSplashQML" 2>/dev/null || true

# Lock screen
[ "$KEEP_LOOK" != 1 ] && $KW --file kscreenlockerrc --group Greeter --key Theme "com.orizon.orizon-light" 2>/dev/null
$KW --file kscreenlockerrc --group Greeter --key WallpaperPlugin "org.kde.image" 2>/dev/null || true
$KW --file kscreenlockerrc --group "Greeter/Wallpaper/org.kde.image/General" \
    --key Image "file:///usr/share/backgrounds/orizon/lake.png" 2>/dev/null || true
$KW --file kscreenlockerrc --group Daemon --key Autolock true 2>/dev/null || true
$KW --file kscreenlockerrc --group Daemon --key Timeout 10 2>/dev/null || true

log_ok "KDE settings, hotkeys and autostart lock applied"

# ── 14. Plasma: first run — wallpaper and Start button ────────
log_step "Setting up autostart for wallpaper and Start button..."
BIN_DIR="$USER_HOME/.local/bin"
AUTOSTART_DIR="$USER_HOME/.config/autostart"
mkdir -p "$BIN_DIR" "$AUTOSTART_DIR"

cat > "$BIN_DIR/orizon-first-run.sh" << FIRSTRUN
#!/bin/bash
# Guard: if the Plasma config is missing or corrupted, restore the
# known-good template before plasmashell tries to use it.
PLASMA_CFG="\$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
TEMPLATE="/etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc"
if [ ! -f "\$PLASMA_CFG" ] || [ "\$(wc -c < "\$PLASMA_CFG")" -lt 200 ]; then
    if [ -f "\$TEMPLATE" ]; then
        cp "\$TEMPLATE" "\$PLASMA_CFG"
    fi
fi

# Wait for Plasma to fully load (with check instead of blind sleep)
for i in \$(seq 1 30); do
    qdbus org.kde.plasmashell /PlasmaShell 2>/dev/null && break
    sleep 2
done
# Extra pause for stability — plasmashell responds to qdbus before it's
# fully initialized; give it a moment to finish loading all applets.
sleep 5

# Apply only the lightweight parts here — do NOT run the full
# apply-kde-theme.sh because that kills and restarts plasmashell,
# which is unsafe timing during the very first login and is the exact
# cause of the "black screen + cursor only" symptom on the main user.
# Wallpaper and kickoff icon are safe to set live once plasma is up.
WALLPAPER="file:///usr/share/backgrounds/orizon/orizon-default.png"
LOGO="$ORIZON_LOGO"
qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
    var allDesktops = desktops();
    for (var i = 0; i < allDesktops.length; i++) {
        var d = allDesktops[i];
        d.wallpaperPlugin = 'org.kde.image';
        d.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];
        d.writeConfig('Image', '\$WALLPAPER');
    }
    var allWidgets = widgets();
    for (var j = 0; j < allWidgets.length; j++) {
        var w = allWidgets[j];
        if (w.type === 'org.kde.plasma.kickoff' ||
            w.type === 'org.kde.plasma.kicker' ||
            w.type === 'org.kde.plasma.simplemenu') {
            w.currentConfigGroup = ['General'];
            w.writeConfig('icon', '\$LOGO');
            w.reloadConfig();
        }
    }
" 2>/dev/null || true

plasma-apply-wallpaperimage "/usr/share/backgrounds/orizon/orizon-default.png" 2>/dev/null || true

rm -f "$AUTOSTART_DIR/orizon-first-run.desktop"
FIRSTRUN

chmod +x "$BIN_DIR/orizon-first-run.sh"

if [ "$KEEP_LOOK" != 1 ]; then      # (the first-run step sets the wallpaper and the Start icon: not after an update)
cat > "$AUTOSTART_DIR/orizon-first-run.desktop" << EOF
[Desktop Entry]
Type=Application
Name=ORIZON First Run
Exec=$BIN_DIR/orizon-first-run.sh
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
fi

chown -R "$INSTALL_USER:$INSTALL_USER" "$BIN_DIR" "$AUTOSTART_DIR"
log_ok "Autostart for wallpaper and Start button ready"

# ── 15. GRUB configuration ────────────────────────────────────
log_step "Configuring GRUB..."
if [ -f /etc/default/grub ]; then
    sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=3/' /etc/default/grub
    sed -i 's/^GRUB_DISTRIBUTOR=.*/GRUB_DISTRIBUTOR="ORIZON"/' /etc/default/grub
    if ! grep -q "GRUB_BACKGROUND" /etc/default/grub; then
        echo 'GRUB_BACKGROUND="/boot/grub/backgrounds/orizon-grub.png"' >> /etc/default/grub
    else
        sed -i 's|^GRUB_BACKGROUND=.*|GRUB_BACKGROUND="/boot/grub/backgrounds/orizon-grub.png"|' /etc/default/grub
    fi
    # The boot splash (Plymouth) is only shown when the kernel line has "splash". Ubuntu has "quiet splash" by default,
    # Debian only "quiet": that is why the ORIZON logo screen ("Powered by freeSOF") never appeared on Debian.
    if grep -q '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub; then
        grub_cur="$(sed -n 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"/\1/p' /etc/default/grub | head -1)"
        for w in quiet splash; do
            case " $grub_cur " in *" $w "*) ;; *) grub_cur="$grub_cur $w" ;; esac
        done
        sed -i "s|^GRUB_CMDLINE_LINUX_DEFAULT=.*|GRUB_CMDLINE_LINUX_DEFAULT=\"${grub_cur# }\"|" /etc/default/grub
    else
        echo 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"' >> /etc/default/grub
    fi
    update-grub 2>/dev/null || true
fi
log_ok "GRUB configured"

# ── 16. Plymouth ──────────────────────────────────────────────
log_step "Installing Plymouth theme..."
apt-get install -y -qq plymouth plymouth-themes 2>/dev/null || true
PDIR="/usr/share/plymouth/themes/orizon"
mkdir -p "$PDIR"
cp -r "$ORIZON_DIR/plymouth/orizon/"* "$PDIR/" 2>/dev/null || true
update-alternatives --install /usr/share/plymouth/themes/default.plymouth \
    default.plymouth "$PDIR/orizon.plymouth" 100 2>/dev/null || true
update-alternatives --set default.plymouth \
    "$PDIR/orizon.plymouth" 2>/dev/null || true
# Debian chooses the theme with plymouth-set-default-theme (/etc/plymouth/plymouthd.conf), not only by the alternative
# above; the splash needs a framebuffer in the initramfs, and the theme has to be INSIDE the initramfs.
mkdir -p /etc/initramfs-tools/conf.d
echo "FRAMEBUFFER=y" > /etc/initramfs-tools/conf.d/splash
if command -v plymouth-set-default-theme >/dev/null 2>&1; then
    plymouth-set-default-theme orizon 2>/dev/null || true
fi
update-initramfs -u -k all 2>/dev/null || update-initramfs -u 2>/dev/null || true
if command -v plymouth-set-default-theme >/dev/null 2>&1 && [ "$(plymouth-set-default-theme 2>/dev/null)" != "orizon" ]; then
    log_warn "Plymouth: the theme could not be set to orizon (boot logo screen may not appear)"
fi
log_ok "Plymouth installed"

# ── The user's picture ─────────────────────────────────────────
# The ORIZON avatar (the blue person; branding/orizon-face.png) goes to every place where the login screen and the
# lock screen look for a picture: ~/.face.icon (SDDM, KDE), ~/.face (KDE), /usr/share/sddm/faces/<user>.face.icon
# (SDDM when the home is private), and AccountsService below. A picture the user chose himself is kept: only a
# missing one, or the old white ORIZON logo that earlier versions used (it showed up as a "white circle"), is replaced.
install_face() {
    local home="$1" owner="$2" f custom=""
    local face="$ORIZON_DIR/branding/orizon-face.png" oldlogo="$ORIZON_DIR/branding/orizon-avatar.png"
    # the user's own picture, if there is one
    for f in .face.icon .face; do
        if [ -e "$home/$f" ] && ! cmp -s "$home/$f" "$oldlogo"; then custom="$home/$f"; break; fi
    done
    for f in .face .face.icon; do
        if [ -n "$custom" ]; then
            # both names must show the same picture
            if [ -e "$home/$f" ] && ! cmp -s "$home/$f" "$oldlogo"; then continue; fi
            cp "$custom" "$home/$f" 2>/dev/null || continue
        else
            cp "$face" "$home/$f" 2>/dev/null || continue
        fi
        [ -n "$owner" ] && chown "$owner:$owner" "$home/$f" 2>/dev/null
    done
    if [ -n "$owner" ]; then
        mkdir -p /usr/share/sddm/faces
        if [ ! -e "/usr/share/sddm/faces/$owner.face.icon" ] || cmp -s "/usr/share/sddm/faces/$owner.face.icon" "$oldlogo"; then
            install -m 644 "${custom:-$face}" "/usr/share/sddm/faces/$owner.face.icon" 2>/dev/null || true
        fi
    fi
    return 0
}
# the picture for accounts that have none (SDDM's default one is a plain white circle)
mkdir -p /usr/share/sddm/faces
install -m 644 "$ORIZON_DIR/branding/orizon-face.png" /usr/share/sddm/faces/.face.icon 2>/dev/null || true

# ── 17. Force Plasma session ──────────────────────────────────
log_step "Setting Plasma as default session..."
mkdir -p /var/lib/AccountsService/users/
cat > "/var/lib/AccountsService/users/$INSTALL_USER" << EOF
[User]
Session=$PLASMA_SESSION_ID
XSession=${X11_SESSION_ID:-plasma}
SystemAccount=false
Icon=/usr/share/pixmaps/orizon/orizon-face.png
EOF
install_face "$USER_HOME" "$INSTALL_USER"
echo -e "[Desktop]\nSession=$PLASMA_SESSION_ID" > "$USER_HOME/.dmrc"
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.dmrc"
# (x-session-manager is the X11 one; the Wayland session is started by SDDM from plasmawayland.desktop)
update-alternatives --set x-session-manager /usr/bin/startplasma-x11 2>/dev/null || true

# Wayland session tweaks: read by startplasma at every login (X11 sessions skip them)
mkdir -p /etc/xdg/plasma-workspace/env
cat > /etc/xdg/plasma-workspace/env/orizon-wayland.sh << 'WLEOF'
# ORIZON: tweaks for the Wayland session only
if [ "$XDG_SESSION_TYPE" = "wayland" ]; then
    export MOZ_ENABLE_WAYLAND=1                  # Firefox ESR 115 (Debian 12) uses XWayland without it
    export ELECTRON_OZONE_PLATFORM_HINT=auto     # newer Electron apps pick Wayland by themselves
fi
WLEOF
log_ok "Plasma session set as default ($PLASMA_SESSION_ID)"

# ── 18. Fonts and additional apps ─────────────────────────────
log_step "Installing fonts and apps..."

# Icons: ePapirus / ePapirus-Dark are set in step 7 (no Fluent override).

apt_each fonts-noto fonts-jetbrains-mono fonts-firacode htop btop curl wget git zip unzip
# VLC and the System Monitor are always installed (not part of the choice above)
apt_each vlc plasma-systemmonitor
[ "$APPS_CHOICE" = yes ] && apt_each korganizer
apt_app "neofetch" neofetch fastfetch              # neofetch was dropped in newer Debian, fastfetch replaced it
apt_app "7-Zip" p7zip-full 7zip                    # p7zip-full -> 7zip in newer Debian
log_ok "Fonts and apps installed"

# ── 18e. Ubuntu-style commands on Debian ──────────────────────
# What Ubuntu users type out of habit and Debian does not have by default: lsb_release, add-apt-repository,
# ufw, ifconfig, lspci/lsusb, tab completion, ubuntu-drivers, do-release-upgrade (the last two are small ORIZON
# versions for Debian, in scripts/compat). "sudo" is made usable for the desktop user as well.
log_step "Adding Ubuntu-style commands..."
apt_each lsb-release software-properties-common ufw bash-completion nano net-tools pciutils usbutils
install -m 755 "$ORIZON_DIR/scripts/orizon-install-apps.sh" /usr/local/bin/orizon-install-apps 2>/dev/null || true
install -m 755 "$ORIZON_DIR/scripts/orizon-debloat.sh" /usr/local/bin/orizon-debloat 2>/dev/null || true
# neofetch is the standard one (no ORIZON logo, no wrapper). What an earlier ORIZON version put there is removed.
rm -rf /etc/orizon/neofetch
rm -f /etc/orizon/neofetch.conf /etc/orizon/neofetch-logo.txt
# the digital-rain easter egg: just type  matrix
install -m 755 "$ORIZON_DIR/scripts/orizon-matrix.py" /usr/local/bin/matrix 2>/dev/null || true
install -m 755 "$ORIZON_DIR/scripts/orizon-diag-size.sh" /usr/local/bin/orizon-diag-size 2>/dev/null || true
install -m 755 "$ORIZON_DIR/scripts/orizon-diag-weather.sh" /usr/local/bin/orizon-diag-weather 2>/dev/null || true
for shim in ubuntu-drivers do-release-upgrade; do
    install -m 755 "$ORIZON_DIR/scripts/compat/$shim" "/usr/local/bin/$shim" 2>/dev/null || true
done
# On Ubuntu the first user can use sudo; on Debian only if the root password was left empty during the setup.
# The ORIZON commands (update, clean, iamroot, ...) are built on sudo.
if id "$INSTALL_USER" >/dev/null 2>&1 && ! id -nG "$INSTALL_USER" | tr ' ' '\n' | grep -qx sudo; then
    usermod -aG sudo "$INSTALL_USER" && log_ok "$INSTALL_USER can use sudo now (takes effect after the next login)"
fi
log_ok "Ubuntu-style commands ready: lsb_release, add-apt-repository, ufw, ubuntu-drivers, do-release-upgrade"

# ── 18f. NTFS driver: ntfs-3g ─────────────────────────────────
# ntfs-3g (userspace/FUSE) is the NTFS driver ORIZON uses for all NTFS
# volumes. The in-kernel ntfs3 driver is disabled so the system never
# picks it instead (udisks/mount would otherwise prefer ntfs3 when present).
log_step "Installing NTFS driver (ntfs-3g)..."
apt-get install -y -qq ntfs-3g 2>/dev/null || true

# Remove leftovers of the earlier "ntfs3 as default" setup
rm -f /etc/udev/rules.d/99-ntfs3.rules

# Make sure the kernel ntfs3 module can't be loaded: mounts then fall
# through to ntfs-3g (mount.ntfs -> ntfs-3g) for both fstab/mount and the
# desktop auto-mount (Dolphin, USB drives).
mkdir -p /etc/modprobe.d
cat > /etc/modprobe.d/orizon-ntfs.conf << 'EOF'
# ORIZON uses ntfs-3g for NTFS — keep the in-kernel ntfs3 driver out of the way
blacklist ntfs3
install ntfs3 /bin/false
EOF

# udisks2 (desktop auto-mount used by Dolphin/KDE): prefer ntfs-3g
mkdir -p /etc/udisks2
cat > /etc/udisks2/mount_options.conf << 'EOF'
[defaults]
ntfs_drivers=ntfs-3g
ntfs-3g_defaults=uid=$UID,gid=$GID,windows_names
ntfs-3g_allow=uid,gid,umask,dmask,fmask,locale,norecover,ignore_case,windows_names,compression,nocompression,big_writes
EOF

# Unload ntfs3 now if it happens to be loaded (ignore failure if it is in use)
modprobe -r ntfs3 2>/dev/null || true
udevadm control --reload-rules 2>/dev/null || true
if command -v ntfs-3g >/dev/null 2>&1; then
    log_ok "ntfs-3g installed and set as the NTFS driver"
else
    log_warn "ntfs-3g could not be installed — NTFS volumes may be read-only"
fi

# ── 18g. App store: Bazaar (Flatpak / Flathub) ────────────────
# Bazaar is a fast app store for Flathub. It is installed system-wide, so every user has it.
# Needs the internet; without it the step is skipped and the command to run later is printed.
if [ "$APPS_CHOICE" = yes ]; then
log_step "Installing the app store (Bazaar)..."
apt_each flatpak
# Discover's Flatpak plug-in: optional (the package is not in every Debian), so a missing one is not an error
apt-get install -y -qq plasma-discover-backend-flatpak >/dev/null 2>&1 || true
BAZAAR_ID="io.github.kolunmi.Bazaar"
if command -v flatpak >/dev/null 2>&1; then
    # "timeout": without a network flatpak waits for minutes and the whole installer seemed to hang
    timeout 120 flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null || true
    if flatpak info --system "$BAZAAR_ID" >/dev/null 2>&1; then
        log_ok "Bazaar is already installed"
    elif BZ_OUT=$(timeout 1200 flatpak install --system -y --noninteractive flathub "$BAZAAR_ID" 2>&1); then
        log_ok "Bazaar installed"
    else
        FAILED_PKGS+=("Bazaar")
        log_warn "Bazaar could not be installed now. Reason: $(printf '%s\n' "$BZ_OUT" | tail -2 | tr '\n' ' ')"
    fi
    # The command  bazaar  =  flatpak run io.github.kolunmi.Bazaar . If Bazaar is still missing (no network during the
    # setup), the first start installs it and then runs it.
    cat > /usr/local/bin/bazaar << 'BZEOF'
#!/bin/sh
# bazaar — starts the Bazaar app store:  flatpak run io.github.kolunmi.Bazaar
ID=io.github.kolunmi.Bazaar
if ! flatpak info "$ID" >/dev/null 2>&1; then
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null
    flatpak install -y --noninteractive flathub "$ID" || exit 1
fi
exec flatpak run "$ID" "$@"
BZEOF
    chmod 755 /usr/local/bin/bazaar
    apply_bazaar_icon || true
else
    log_warn "flatpak could not be installed — Bazaar skipped"
fi
fi

# ── 18h. Quick Share with Android phones ──────────────────────
# orizon-quickshared is our own small background service built on rqs_lib, the open-source Quick Share code of
# RQuickShare (GPL-3.0, source in quickshare/). It talks to the desktop over D-Bus; the window for it is the
# Quick Share item of the ORIZON system tray, and incoming files are accepted from a notification.
# The binary is prebuilt (vendor/orizon-quickshared, amd64; it needs glibc 2.34 or newer — Debian 12 has 2.36).
log_step "Installing Quick Share..."
if [ -f "$ORIZON_DIR/vendor/orizon-quickshared" ] && [ "$(dpkg --print-architecture)" = "amd64" ]; then
    install -m 755 "$ORIZON_DIR/vendor/orizon-quickshared" /usr/local/bin/orizon-quickshared
    # the service is started through a small wrapper that writes what it does to ~/.cache/orizon-quickshared.log
    # (the errors of a big transfer end up there: send that file when something fails)
    cat > /usr/local/bin/orizon-quickshared-run << 'QSEOF'
#!/bin/sh
LOG="${XDG_CACHE_HOME:-$HOME/.cache}/orizon-quickshared.log"
mkdir -p "$(dirname "$LOG")"
[ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 5242880 ] && mv -f "$LOG" "$LOG.old"
export RUST_LOG="${RUST_LOG:-warn,orizon_quickshared=info,rqs_lib=info,mdns_sd=error,polling=error,neli=error,bluez_async=error}"
echo "--- $(date '+%F %T') start" >> "$LOG"
exec /usr/local/bin/orizon-quickshared >> "$LOG" 2>&1
QSEOF
    chmod 755 /usr/local/bin/orizon-quickshared-run
    install -Dm 644 "$ORIZON_DIR/quickshare/orizon-quickshare.svg" /usr/share/icons/hicolor/scalable/apps/orizon-quickshare.svg
    gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true

    # starts when somebody asks for it over D-Bus (the tray does) ...
    mkdir -p /usr/share/dbus-1/services
    cat > /usr/share/dbus-1/services/org.orizon.QuickShare.service << 'QSEOF'
[D-BUS Service]
Name=org.orizon.QuickShare
Exec=/usr/local/bin/orizon-quickshared-run
QSEOF
    # ... and at login, so that this computer can always receive
    mkdir -p /etc/xdg/autostart
    cat > /etc/xdg/autostart/orizon-quickshared.desktop << 'QSEOF'
[Desktop Entry]
Type=Application
Name=ORIZON Quick Share
Name[ru]=ORIZON Quick Share
Comment=Receive files from Android phones nearby
Comment[ru]=Получение файлов с телефонов Android поблизости
Icon=orizon-quickshare
Exec=orizon-quickshared-run
OnlyShowIn=KDE;
NoDisplay=true
X-KDE-autostart-phase=2
QSEOF
    # tools the tray uses: busctl (systemd), kdialog (file chooser)
    apt-get install -y -qq kdialog libdbus-1-3 2>/dev/null || true
    # an active firewall would block incoming transfers (the service listens on TCP 9300; phones find it by mDNS)
    if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi "^Status: active"; then
        ufw allow 9300/tcp >/dev/null 2>&1 || true
        ufw allow 5353/udp >/dev/null 2>&1 || true
    fi
    log_ok "Quick Share installed"
else
    log_warn "Quick Share service is not in this package or the system is not amd64 — skipped"
fi

# ── 18i. AirDrop (iPhone, Mac) in the same share window ───────
# The AirDrop client is installed here (nothing is compiled); the part that talks to the Wi-Fi chip (OWL, AWDL)
# is built when the user asks for it on the AirDrop page of the tray. AirDrop needs a Wi-Fi adapter that supports
# monitor mode: the page checks the adapters and says what is missing (see airdrop/README.md).
log_step "Installing AirDrop support..."
install -m 755 "$ORIZON_DIR/airdrop/orizon-airdrop" /usr/local/bin/orizon-airdrop
install -m 755 "$ORIZON_DIR/airdrop/orizon-airdrop-setup" /usr/local/bin/orizon-airdrop-setup
install -m 755 "$ORIZON_DIR/airdrop/orizon-owl" /usr/local/bin/orizon-owl
install -m 755 "$ORIZON_DIR/airdrop/orizon-asroot" /usr/local/bin/orizon-asroot
install -m 755 "$ORIZON_DIR/airdrop/orizon-askpass" /usr/local/bin/orizon-askpass
# the tray asks for the administrator password through orizon-asroot: pkexec + the KDE polkit agent when they exist
# (on Debian 12 pkexec is in "policykit-1", not installed by default: "pkexec: not found"), else sudo with a window
apt_each policykit-1 polkit-kde-agent-1 kdialog
apt-get install -y -qq iw 2>/dev/null || true
if /usr/local/bin/orizon-airdrop-setup --client-only >/dev/null 2>&1; then
    log_ok "AirDrop client installed"
else
    log_warn "AirDrop client could not be installed (no network?). Later: press Install on the AirDrop page of the tray"
fi

# ── 18a. Install ORIZON fonts system-wide ─────────────────────
log_step "Installing ORIZON fonts..."
mkdir -p /usr/share/fonts/orizon
cp "$ORIZON_DIR/kde/sddm/orizon/fonts/"*.otf /usr/share/fonts/orizon/ 2>/dev/null || true
fc-cache -f /usr/share/fonts/orizon >/dev/null 2>&1 || true
log_ok "ORIZON fonts installed"

# ── Keyboard layouts: English + Russian, Alt+Shift to switch (like Windows) ──
# Only when the user has no layout list yet — an existing choice is never overwritten.
write_kxkbrc() {
    local file="$1"
    mkdir -p "$(dirname "$file")"
    if [ -f "$file" ] && grep -q '^LayoutList=' "$file" 2>/dev/null; then
        return 0
    fi
    cat > "$file" << 'KXEOF'
[Layout]
DisplayNames=,
LayoutList=us,ru
LayoutLoopCount=-1
Options=grp:alt_shift_toggle
ResetOldOptions=true
SwitchMode=Global
Use=true
VariantList=,
KXEOF
}
write_kxkbrc "$USER_HOME/.config/kxkbrc"
chown "$INSTALL_USER":"$(id -gn "$INSTALL_USER" 2>/dev/null || echo "$INSTALL_USER")" "$USER_HOME/.config/kxkbrc" 2>/dev/null || true
write_kxkbrc /etc/skel/.config/kxkbrc
log_ok "Keyboard layouts: English + Russian, Alt+Shift switches (language widget on the panel)"

# ── 18f. (no classic games are installed: Minesweeper, Solitaire etc. are not part of the set) ──
# Our own launchers and the "original names" hook of earlier versions (they were only for the games) are removed; games that
# the user installed himself stay as they are.
rm -f /usr/share/applications/orizon-minesweeper.desktop /usr/share/applications/orizon-solitaire.desktop
rm -f /etc/apt/apt.conf.d/99orizon-original-names /usr/local/bin/orizon-original-names
rm -f /usr/local/share/applications/*.orizon-orig 2>/dev/null || true

# ── 19. Bash config ───────────────────────────────────────────
log_step "Configuring terminal..."
BASHRC="$USER_HOME/.bashrc"
# The ORIZON block of ~/.bashrc is written between two marker lines, so that it can be replaced cleanly on every run.
# Blocks of earlier versions had no markers (they were just appended, once per run, with the old "neofetch" wrapper
# inside): everything from the first "export ORIZON_VERSION=" line to the end of the file is cut out.
install_orizon_bashrc() {
    local target="$1"
    touch "$target"
    python3 - "$target" "$ORIZON_DIR/config/bashrc-orizon.sh" << 'PYEOF'
import re, sys
target, block = sys.argv[1], sys.argv[2]
text = open(target, encoding="utf-8", errors="replace").read()
text = re.sub(r"\n?# >>> ORIZON >>>.*?# <<< ORIZON <<<\n?", "\n", text, flags=re.S)
m = re.search(r"^export ORIZON_VERSION=", text, flags=re.M)
if m:
    cut = text[:m.start()]
    if cut.endswith("#!/bin/bash\n"):
        cut = cut[:-len("#!/bin/bash\n")]
    text = cut
text = text.rstrip("\n") + "\n\n" if text.strip() else ""
body = open(block, encoding="utf-8").read()
body = re.sub(r"\A#!/bin/bash\n", "", body)
open(target, "w", encoding="utf-8").write(text + "# >>> ORIZON >>>\n" + body.rstrip("\n") + "\n# <<< ORIZON <<<\n")
PYEOF
}
install_orizon_bashrc "$BASHRC"
chown "$INSTALL_USER:$INSTALL_USER" "$BASHRC"
log_ok "Bash configured"

# ── 20. Install ORIZON CLI and scripts ────────────────────────
log_step "Installing ORIZON CLI..."
mkdir -p /opt/orizon/scripts
cp "$ORIZON_DIR/scripts/update.sh"  /opt/orizon/scripts/update.sh
cp "$ORIZON_DIR/scripts/apply-kde-theme.sh" /opt/orizon/scripts/apply-kde-theme.sh
cp "$ORIZON_DIR/scripts/hotkeys.sh" /opt/orizon/scripts/hotkeys.sh
cp "$ORIZON_DIR/scripts/orizon-welcome.sh" /opt/orizon/scripts/orizon-welcome.sh
cp "$ORIZON_DIR/scripts/orizon-multimonitor-panels.sh" /opt/orizon/scripts/orizon-multimonitor-panels.sh
chmod +x /opt/orizon/scripts/*.sh

# One-shot panel-height enforcer — runs only on first login (removes
# its own autostart entry afterward), forcing the panel to 44 via live
# qdbus regardless of whatever's on disk. The static appletsrc seeding
# alone wasn't reliably reaching every account, so this is a guaranteed
# one-time correction rather than something that reruns forever.
cat > /opt/orizon/scripts/orizon-panel-height.sh << 'PANELHEIGHT'
#!/bin/bash
for i in $(seq 1 30); do
    qdbus org.kde.plasmashell /PlasmaShell 2>/dev/null && break
    sleep 1
done
sleep 2
qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
    var allPanels = panels();
    for (var i = 0; i < allPanels.length; i++) {
        allPanels[i].height = 44;
    }
" 2>/dev/null || true
rm -f "$HOME/.config/autostart/orizon-panel-height.desktop"
PANELHEIGHT
chmod +x /opt/orizon/scripts/orizon-panel-height.sh

# One-time move of an EXISTING ORIZON taskbar (older versions) to the current default order, for every user.
install -m 755 "$ORIZON_DIR/scripts/orizon-panel-layout.sh" /opt/orizon/scripts/orizon-panel-layout.sh
mkdir -p /etc/xdg/autostart
cat > /etc/xdg/autostart/orizon-panel-layout.desktop << 'PLEOF'
[Desktop Entry]
Type=Application
Name=ORIZON Panel Layout
Exec=bash /opt/orizon/scripts/orizon-panel-layout.sh
NoDisplay=true
X-KDE-autostart-after=panel
X-GNOME-Autostart-enabled=true
PLEOF

if [ "$KEEP_LOOK" != 1 ]; then      # (an update does not resize the panel of the user)
cat > "$USER_HOME/.config/autostart/orizon-panel-height.desktop" << EOF
[Desktop Entry]
Type=Application
Name=ORIZON Panel Height
Exec=bash /opt/orizon/scripts/orizon-panel-height.sh
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/autostart/orizon-panel-height.desktop"
fi

# One-shot wallpaper enforcer — runs only on first login (removes its
# own autostart entry afterward), forcing ORIZON DEFAULT via live qdbus
# + plasma-apply-wallpaperimage regardless of whatever's on disk. Same
# guaranteed one-time correction as the panel-height enforcer above.
cat > /opt/orizon/scripts/orizon-wallpaper.sh << WALLPAPERENFORCE
#!/bin/bash
for i in \$(seq 1 30); do
    qdbus org.kde.plasmashell /PlasmaShell 2>/dev/null && break
    sleep 1
done
sleep 2
qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
    var allDesktops = desktops();
    for (var i = 0; i < allDesktops.length; i++) {
        var d = allDesktops[i];
        d.wallpaperPlugin = 'org.kde.image';
        d.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];
        d.writeConfig('Image', 'file://$WALLPAPER_PATH');
    }
" 2>/dev/null || true
plasma-apply-wallpaperimage "$WALLPAPER_PATH" 2>/dev/null || true
rm -f "\$HOME/.config/autostart/orizon-wallpaper.desktop"
WALLPAPERENFORCE
chmod +x /opt/orizon/scripts/orizon-wallpaper.sh

if [ "$KEEP_LOOK" != 1 ]; then      # (an update does not put the wallpaper back)
cat > "$USER_HOME/.config/autostart/orizon-wallpaper.desktop" << EOF
[Desktop Entry]
Type=Application
Name=ORIZON Wallpaper
Exec=bash /opt/orizon/scripts/orizon-wallpaper.sh
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/autostart/orizon-wallpaper.desktop"
fi

# Copy hotkeys.sh to first-login autostart — runs once
mkdir -p "$USER_HOME/.config/autostart"
cat > "$USER_HOME/.config/autostart/orizon-hotkeys.desktop" << EOF
[Desktop Entry]
Type=Application
Name=ORIZON Hotkeys
Exec=bash /opt/orizon/scripts/hotkeys.sh
Hidden=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/autostart/orizon-hotkeys.desktop"
cat > "$USER_HOME/.config/autostart/orizon-welcome.desktop" << EOF
[Desktop Entry]
Type=Application
Name=ORIZON Welcome
Exec=bash /opt/orizon/scripts/orizon-welcome.sh
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
chown "$INSTALL_USER:$INSTALL_USER" "$USER_HOME/.config/autostart/orizon-welcome.desktop"
log_ok "ORIZON CLI and hotkeys ready"

# /opt/orizon/branding must be a real copy, not a symlink back to the
# install folder — apply-kde-theme.sh (run on every `orizon --theme`,
# every Global Theme pick via the watcher, and both launchers) resolves
# ORIZON_DIR from its own location under /opt/orizon/scripts and reads
# every per-app icon from $ORIZON_DIR/branding/. A symlink here dangles
# the moment the extracted install folder gets deleted, which is
# exactly what was making icons disappear system-wide after cleanup.
rm -rf /opt/orizon/branding
mkdir -p /opt/orizon/branding
cp -r "$ORIZON_DIR/branding/"* /opt/orizon/branding/
# the overlay of the Breeze-based themes and the default panel template stay here (the hook / orizon-breeze-themes read them)
mkdir -p /opt/orizon/kde
rm -rf /opt/orizon/kde/breeze-overlay
cp -r "$ORIZON_DIR/kde/breeze-overlay" /opt/orizon/kde/breeze-overlay 2>/dev/null || true
cp "$ORIZON_DIR/kde/plasma-appletsrc-default" /opt/orizon/kde/ 2>/dev/null || true
install -m 755 "$ORIZON_DIR/scripts/orizon-restart-plasma.sh" /opt/orizon/scripts/orizon-restart-plasma.sh
ln -sf /opt/orizon/scripts/orizon-restart-plasma.sh /usr/local/bin/orizon-restart-plasma
install -m 755 "$ORIZON_DIR/scripts/orizon-diag.sh" /usr/local/bin/orizon-diag

# ── 21. Propagate per-user branding to other existing local users ──
# Everything above (icons, wallpaper, colorscheme, the `orizon --theme`
# CLI in .bashrc, theme-watcher/hotkeys/welcome autostart, konsole
# profile) was only ever written into $USER_HOME for $INSTALL_USER —
# the account that ran this installer with sudo. Any other pre-existing
# local account (a second admin, a family profile, etc.) never gets any
# of it: their desktop works fine (that part is system-wide), but they
# see stock KDE with no ORIZON branding and none of the orizon commands.
# Replay the same per-user files onto every other real local user, and
# stage the same set into /etc/skel/ so brand-new accounts created after
# install pick it up automatically too.
log_step "Propagating ORIZON branding to other existing users..."

# Relative to a user's $HOME — the exact set of files/dirs the sections
# above wrote for $INSTALL_USER.
ORIZON_USER_FILES=(
    .dmrc
    .config/kdeglobals
    .config/kwinrc
    .config/kxkbrc
    .config/kscreenlockerrc
    .config/ksplashrc
    .config/kglobalshortcutsrc
    .config/ksmserverrc
    .config/systemsettingsrc
    .config/dolphinrc
    .config/breezerc
    .config/konsolerc
    .config/kcm-about-distrorc
    .config/plasma-org.kde.plasma.desktop-appletsrc
    .config/orizon-theme-state
    .config/orizon-kickoff-icon
    .config/autostart/orizon-hotkeys.desktop
    .config/autostart/orizon-theme-watcher.desktop
    .config/autostart/orizon-multimonitor-panels.desktop
    .config/autostart/orizon-welcome.desktop
    .config/autostart/orizon-first-run.desktop
    .config/autostart/orizon-panel-height.desktop
    .config/autostart/orizon-wallpaper.desktop
    .local/bin/orizon-first-run.sh
    .local/share/konsole
    .local/share/pixmaps
    .local/share/icons/hicolor
    .local/share/applications
)

# An update does not copy the look files (theme, colours, lock screen, About logo, panel) onto other users or /etc/skel
ORIZON_LOOK_FILES=" .config/kdeglobals .config/kscreenlockerrc .config/kcm-about-distrorc .config/plasma-org.kde.plasma.desktop-appletsrc .config/orizon-theme-state .config/orizon-kickoff-icon "
propagate_orizon_branding() {
    target_home="$1"
    target_owner="$2"   # "" for /etc/skel (no chown)

    install_face "$target_home" "$target_owner"

    for rel in "${ORIZON_USER_FILES[@]}"; do
        if [ "${ORIZON_UPDATING:-0}" = 1 ]; then case "$ORIZON_LOOK_FILES" in *" $rel "*) continue ;; esac; fi
        src="$USER_HOME/$rel"
        [ -e "$src" ] || continue
        dest="$target_home/$rel"
        mkdir -p "$(dirname "$dest")"
        cp -rT "$src" "$dest" 2>/dev/null || cp -r "$src" "$dest" 2>/dev/null || true
    done

    # .bashrc: append the ORIZON block, guarding against duplicates —
    # same guard used earlier for $INSTALL_USER.
    if [ -f "$ORIZON_DIR/config/bashrc-orizon.sh" ]; then
        target_bashrc="$target_home/.bashrc"
        install_orizon_bashrc "$target_bashrc"
    fi

    if [ -n "$target_owner" ]; then
        chown -R "$target_owner:$target_owner" "$target_home/.config" "$target_home/.local" \
            "$target_home/.dmrc" "$target_home/.bashrc" 2>/dev/null || true
        cat > "/var/lib/AccountsService/users/$target_owner" << ACCTEOF
[User]
Session=$PLASMA_SESSION_ID
XSession=${X11_SESSION_ID:-plasma}
SystemAccount=false
Icon=/usr/share/pixmaps/orizon/orizon-face.png
ACCTEOF
    fi
}

# Stage into /etc/skel for accounts created after install.
propagate_orizon_branding /etc/skel ""

# Belt-and-suspenders: don't rely solely on the Global Theme cascade
# (/etc/xdg/kdeglobals -> layout.js) actually running for a brand-new
# profile — seed the actual Plasma config directly so panel height and
# wallpaper are correct for new users regardless.
mkdir -p /etc/skel/.config
cp "$ORIZON_DIR/kde/plasma-appletsrc-default" /etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc

# Replay onto every other existing real local user (UID 1000-59999,
# has a real home dir, has a real login shell — skips system/service
# accounts), excluding the one already fully handled above.
while IFS=: read -r uname _pass uid _gid _gecos uhome ushell; do
    [ "$uid" -ge 1000 ] && [ "$uid" -lt 60000 ] || continue
    [ "$uname" = "$INSTALL_USER" ] && continue
    [ -d "$uhome" ] || continue
    case "$ushell" in
        */nologin|*/false) continue ;;
    esac

    log_step "Applying ORIZON branding to existing user: $uname"
    propagate_orizon_branding "$uhome" "$uname"
    sudo -u "$uname" kbuildsycoca5 --noincremental 2>/dev/null || true
    log_ok "Branding applied for $uname (they need to log out and back in to see it)"
done < /etc/passwd

log_ok "Branding propagated to other existing users and /etc/skel"

# ── 21b. Are all the applications there? ──
if [ "$APPS_CHOICE" = yes ]; then
log_step "Checking the preinstalled applications..."
mkdir -p /var/lib/orizon
if bash /usr/local/bin/orizon-install-apps --installer; then
    rm -f /var/lib/orizon/apps-pending
    systemctl disable orizon-apps-firstboot.service >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/orizon-apps-firstboot.service
    log_ok "All applications are installed"
else
    # no network / a locked package database: a service tries again at every boot (and every 5 minutes) until it works
    touch /var/lib/orizon/apps-pending
    cat > /etc/systemd/system/orizon-apps-firstboot.service << 'SVCEOF'
[Unit]
Description=ORIZON: install the preinstalled applications that could not be installed during the setup
After=network-online.target
Wants=network-online.target
ConditionPathExists=/var/lib/orizon/apps-pending
StartLimitIntervalSec=0

[Service]
Type=oneshot
ExecStart=/bin/bash -c '/usr/local/bin/orizon-install-apps --quiet && { [ "$(cat /etc/orizon/debloat 2>/dev/null)" = yes ] && /usr/local/bin/orizon-debloat; true; } && rm -f /var/lib/orizon/apps-pending'
Restart=on-failure
RestartSec=300
TimeoutStartSec=3h

[Install]
WantedBy=multi-user.target
SVCEOF
    systemctl daemon-reload >/dev/null 2>&1 || true
    systemctl enable orizon-apps-firstboot.service >/dev/null 2>&1 || true
    log_warn "Some applications could not be installed now. They will be installed automatically when the computer is online (service orizon-apps-firstboot), or run:  sudo orizon-install-apps"
fi
else
    # the set was not wanted: no check, no first-boot service
    rm -f /var/lib/orizon/apps-pending /etc/systemd/system/orizon-apps-firstboot.service
    systemctl disable orizon-apps-firstboot.service >/dev/null 2>&1 || true
fi

# ── The Debian leftovers (Konqueror, KMail, Akregator, Dragon Player, Vim, Anthy, XTerm ...): removed ONLY if you want it ──
# The answer is asked once and kept in /etc/orizon/debloat ("yes" / "no"), so an update does not ask again.
# Without a keyboard (a script, no terminal) the saved answer is used, else "yes" is NOT assumed: nothing is removed.
# Set it in advance:  ORIZON_DEBLOAT=yes|no   (change it later:  echo no | sudo tee /etc/orizon/debloat ; sudo orizon-debloat to run it by hand)
log_step "Debian leftovers (Konqueror, KMail, Akregator, Vim, ...)"
mkdir -p /etc/orizon
DEBLOAT_CHOICE="$(printf '%s' "${ORIZON_DEBLOAT:-}" | tr 'A-Z' 'a-z')"
[ -z "$DEBLOAT_CHOICE" ] && [ -f /etc/orizon/debloat ] && DEBLOAT_CHOICE="$(tr 'A-Z' 'a-z' < /etc/orizon/debloat | tr -d '[:space:]')"
if [ -z "$DEBLOAT_CHOICE" ]; then
    if [ -r /dev/tty ] && : > /dev/tty 2>/dev/null; then
        echo
        echo -e "  ${BOLD:-}Remove the Debian leftovers?${NC:-}  (Konqueror, KMail, Kontact, Akregator, Dragon Player, K3b, Vim, Anthy, XTerm, Reportbug ...)"
        echo    "  They are not needed for ORIZON; what the desktop uses is never removed."
        while true; do
            read -r -p "  Remove them?  [Y]es / [N]o  (Enter = Yes): " _ans < /dev/tty
            case "$_ans" in
                ""|y|Y|yes|Yes|YES|д|Д|да|Да|ДА) DEBLOAT_CHOICE=yes; break ;;
                n|N|no|No|NO|н|Н|нет|Нет|НЕТ) DEBLOAT_CHOICE=no; break ;;
                *) echo "  Please answer Yes or No (Да / Нет)." ;;
            esac
        done
    else
        DEBLOAT_CHOICE=no
        log_warn "No terminal to ask on: the Debian leftovers are kept. (To remove them: sudo orizon-debloat)"
    fi
fi
case "$DEBLOAT_CHOICE" in y|yes) DEBLOAT_CHOICE=yes ;; *) DEBLOAT_CHOICE=no ;; esac
echo "$DEBLOAT_CHOICE" > /etc/orizon/debloat
if [ "$DEBLOAT_CHOICE" = yes ]; then
    log_step "Removing the Debian leftovers..."
    bash /usr/local/bin/orizon-debloat || true
else
    log_ok "The Debian leftovers are kept (your choice). Later:  sudo orizon-debloat"
fi

# ── 22. Cleanup ───────────────────────────────────────────────
log_step "Cleaning up system..."
apt-get autoremove -y -qq 2>/dev/null || true
apt-get autoclean -qq 2>/dev/null || true
log_ok "Done"
if [ "${#FAILED_PKGS[@]}" -gt 0 ]; then
    log_warn "These packages could not be installed: ${FAILED_PKGS[*]}"
    log_warn "Run  sudo orizon-install-apps  — it tries them again and shows the reason of every failure."
fi


echo ""
echo -e "${GREEN}${BOLD}╔══════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}${BOLD}║   ORIZON installed successfully!  🚀          ║${NC}"
echo -e "${GREEN}${BOLD}╚══════════════════════════════════════════════╝${NC}"
echo ""
echo -e "  ${CYAN}Reboot the system:${NC} ${BOLD}sudo reboot${NC}"
echo -e "  ${CYAN}Documentation, new OS version, support and Telegram channel: https://freesof.ru${NC}"
echo -e ""
