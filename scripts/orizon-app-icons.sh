#!/bin/bash
# orizon-app-icons — gives the ORIZON icons to the applications (a copy of each .desktop file with the new Icon= in
# ~/.local/share/applications). It does NOT depend on the theme (dark / light), so it is no longer part of a theme change:
# it runs once from the installer and again whenever applications are installed later:   orizon-app-icons
# ============================================================
#  ORIZON - Apply KDE Plasma Theme
#  Usage: orizon --theme [light|twilight|dark]
# ============================================================

GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[1;33m'
RED='\033[0;31m'; NC='\033[0m'; BOLD='\033[1m'

# Debian: the command can be "qdbus-qt5" only (the theme was half applied without it: no wallpaper, no panel order)
if ! command -v qdbus >/dev/null 2>&1 && command -v qdbus-qt5 >/dev/null 2>&1; then
    qdbus() { qdbus-qt5 "$@"; }
fi

# ── Paths ─────────────────────────────────────────────────────
SCRIPT_PATH=$(readlink -f "${BASH_SOURCE[0]}")
ORIZON_DIR="$(cd "$(dirname "$SCRIPT_PATH")/.." && pwd)"

ORIZON_LOGO="/usr/share/pixmaps/orizon/orizon-logo.png"
ORIZON_LINK="https://freesof.ru/orizon-os"
WALLPAPER_PATH="/usr/share/backgrounds/orizon/orizon-default.png"
LAKE_WALLPAPER_PATH="/usr/share/backgrounds/orizon/lake.png"

# Application icons
ORIZON_SETTINGS_ICON="$ORIZON_DIR/branding/orizon-settings.png"
ORIZON_EXPLORER_ICON="$ORIZON_DIR/branding/orizon-nautilus-dolphin.png"
ORIZON_ICON_BLUETOOTH="$ORIZON_DIR/branding/orizon-bluetooth.png"
ORIZON_ICON_CALCULATOR="$ORIZON_DIR/branding/orizon-calculator.png"
ORIZON_ICON_CALENDAR="$ORIZON_DIR/branding/orizon-calendar.png"
ORIZON_ICON_DISK="$ORIZON_DIR/branding/orizon-diskusageanalyzer.png"
ORIZON_ICON_DISPLAY="$ORIZON_DIR/branding/orizon-display-ss.png"
ORIZON_ICON_INFO="$ORIZON_DIR/branding/orizon-info.png"
ORIZON_ICON_KONSOLE="$ORIZON_DIR/branding/orizon-konsole.png"
ORIZON_ICON_MEDIAPLAYER="$ORIZON_DIR/branding/orizon-mediaplayer.png"
ORIZON_ICON_NETWORK="$ORIZON_DIR/branding/orizon-network-wifi.png"
ORIZON_ICON_NOTEPAD="$ORIZON_DIR/branding/orizon-notepad.png"
ORIZON_ICON_OFFSYSTEM="$ORIZON_DIR/branding/orizon-offsystem.png"
ORIZON_ICON_PHOTOS="$ORIZON_DIR/branding/orizon-photos.png"
ORIZON_ICON_SHOP="$ORIZON_DIR/branding/orizon-shop.png"
ORIZON_ICON_TRASHBIN="$ORIZON_DIR/branding/orizon-trashbin.png"
ORIZON_ICON_TRASHBIN_FULL="$ORIZON_DIR/branding/orizon-trashbin-full.png"
ORIZON_ICON_BAZAAR="$ORIZON_DIR/branding/orizon-marketu.png"

# Interface font: the Ubuntu font if it is really installed (in Debian it is in "non-free"), else Noto Sans
# (Ubuntu 11 pt and Noto Sans 10 pt give the same grid unit — see install-kde.sh)
if [ "$(fc-match -f '%{family}' Ubuntu 2>/dev/null | cut -d, -f1)" = "Ubuntu" ]; then UI_FONT="Ubuntu"; UI_PT=11; else UI_FONT="Noto Sans"; UI_PT=10; fi
ORIZON_ICON_SYSMON="$ORIZON_DIR/branding/orizon-sysmon.png"
ORIZON_ICON_LO_WRITER="$ORIZON_DIR/branding/orizon-lo-writer.png"
ORIZON_ICON_LO_CALC="$ORIZON_DIR/branding/orizon-lo-calc.png"
ORIZON_ICON_LO_IMPRESS="$ORIZON_DIR/branding/orizon-lo-impress.png"
ORIZON_ICON_LO_DRAW="$ORIZON_DIR/branding/orizon-lo-draw.png"
ORIZON_ICON_LO_BASE="$ORIZON_DIR/branding/orizon-lo-base.png"
ORIZON_ICON_LO_MATH="$ORIZON_DIR/branding/orizon-lo-math.png"
ORIZON_ICON_ARK="$ORIZON_DIR/branding/orizon-ark.png"
ORIZON_ICON_OKULAR="$ORIZON_DIR/branding/orizon-okular.png"
ORIZON_ICON_SCREENSHOT="$ORIZON_DIR/branding/orizon-screenshot.png"

# ── Helper: apply icon to a .desktop file ────────────────────
# Searches for .desktop in standard paths AND snap paths
set_icon() {
    local icon_path="$1"; shift
    local desktops=("$@")

    if [ ! -f "$icon_path" ]; then
        echo -e "${YELLOW}  ! Icon not found: $icon_path${NC}"
        return 0
    fi

    mkdir -p "$HOME/.local/share/applications"
    for desktop in "${desktops[@]}"; do
        local found=0
        for src_dir in \
            /usr/share/applications \
            /var/lib/flatpak/exports/share/applications \
            "$HOME/.local/share/flatpak/exports/share/applications" \
            /var/lib/snapd/desktop/applications \
            /snap/bin/../current/meta/gui
        do
            if [ -f "$src_dir/$desktop" ]; then
                cp "$src_dir/$desktop" "$HOME/.local/share/applications/$desktop"
                sed -i "s|^Icon=.*|Icon=$icon_path|g" "$HOME/.local/share/applications/$desktop"
                found=1
                break
            fi
        done
        # Warning only in explicit debug mode — don't clutter output
        # [ $found -eq 0 ] && echo -e "${YELLOW}  ! .desktop not found: $desktop${NC}"
    done
}

# ── Helper: icon for snap package (snap-specific filename snap_snap.desktop) ──
# Ubuntu/snap creates files like appname_appname.desktop
set_icon_snap() {
    local icon_path="$1"
    local snap_desktop="$2"   # e.g.: snap-store_snap-store.desktop

    [ ! -f "$icon_path" ] && return 0

    mkdir -p "$HOME/.local/share/applications"
    for src_dir in \
        /var/lib/snapd/desktop/applications \
        /usr/share/applications
    do
        if [ -f "$src_dir/$snap_desktop" ]; then
            cp "$src_dir/$snap_desktop" "$HOME/.local/share/applications/$snap_desktop"
            sed -i "s|^Icon=.*|Icon=$icon_path|g" "$HOME/.local/share/applications/$snap_desktop"
            return 0
        fi
    done
}

# ── 5. Application icons ──────────────────────────────────────
echo -e "${CYAN}[5/8]${NC} ORIZON application icons..."

# File managers (Nautilus + Dolphin)
set_icon "$ORIZON_EXPLORER_ICON" \
    org.gnome.Nautilus.desktop \
    org.kde.dolphin.desktop
# Rename to "Files" — also strip localized Name[xx]=, otherwise KDE prefers
# the translated upstream name over our plain Name= under non-English locales
for desktop in org.gnome.Nautilus.desktop org.kde.dolphin.desktop; do
    dst="$HOME/.local/share/applications/$desktop"
    if [ -f "$dst" ]; then
        sed -i "/^Name\[/d" "$dst"
        sed -i "s|^Name=.*|Name=Files|g" "$dst"
    fi
done

# System Settings — check all known desktop-file IDs (varies by distro/version),
# rename and strip localized Name[xx]= for the same reason as above (this is
# what was showing "Параметры системы KDE" instead of our branding)
for desktop in systemsettings.desktop systemsettings5.desktop org.kde.systemsettings.desktop; do
    set_icon "$ORIZON_SETTINGS_ICON" "$desktop"
    dst="$HOME/.local/share/applications/$desktop"
    if [ -f "$dst" ]; then
        sed -i "/^Name\[/d" "$dst"
        sed -i "s|^Name=.*|Name=Параметры системы|g" "$dst"
        sed -i "/^GenericName\[/d" "$dst"
        # older installers added a bogus --mode flag that systemsettings5 rejects
        sed -i -E 's/ --mode systemsettings_sidebar_mode//g' "$dst"
    fi
done

# Applications
set_icon "$ORIZON_ICON_KONSOLE"     org.kde.konsole.desktop  konsole.desktop
set_icon "$ORIZON_ICON_NOTEPAD"     org.kde.kate.desktop     kate.desktop
set_icon "$ORIZON_ICON_PHOTOS"      org.kde.gwenview.desktop gwenview.desktop
set_icon "$ORIZON_ICON_MEDIAPLAYER" vlc.desktop              org.videolan.VLC.desktop
set_icon "$ORIZON_ICON_CALCULATOR"  org.kde.kcalc.desktop    kcalc.desktop
set_icon "$ORIZON_ICON_CALENDAR"    org.kde.korganizer.desktop org.gnome.Calendar.desktop
set_icon "$ORIZON_ICON_SHOP"        org.kde.discover.desktop

# The ORIZON store icon (it was the Ubuntu store's) is Bazaar's now; Bazaar is a Flatpak, its .desktop is exported to
# the flatpak folders (searched by set_icon above). Discover keeps its own icon (ORIZON_ICON_SHOP, above).
set_icon "$ORIZON_ICON_BAZAAR" io.github.kolunmi.Bazaar.desktop

# System Monitor — standard + snap-specific name
set_icon "$ORIZON_ICON_SYSMON" \
    org.kde.plasma-systemmonitor.desktop \
    gnome-system-monitor.desktop \
    org.gnome.SystemMonitor.desktop \
    ksysguard.desktop
set_icon_snap "$ORIZON_ICON_SYSMON" "gnome-system-monitor_gnome-system-monitor.desktop"

set_icon "$ORIZON_ICON_DISK"        org.kde.filelight.desktop org.gnome.baobab.desktop

# LibreOffice
set_icon "$ORIZON_ICON_LO_WRITER"  libreoffice-writer.desktop
set_icon "$ORIZON_ICON_LO_CALC"    libreoffice-calc.desktop
set_icon "$ORIZON_ICON_LO_IMPRESS" libreoffice-impress.desktop
set_icon "$ORIZON_ICON_LO_DRAW"    libreoffice-draw.desktop
set_icon "$ORIZON_ICON_LO_BASE"    libreoffice-base.desktop
set_icon "$ORIZON_ICON_LO_MATH"    libreoffice-math.desktop
set_icon "$ORIZON_ICON_ARK"        org.kde.ark.desktop        ark.desktop
set_icon "$ORIZON_ICON_OKULAR"     org.kde.okular.desktop     okular.desktop
set_icon "$ORIZON_ICON_SCREENSHOT" org.kde.spectacle.desktop  spectacle.desktop

# System Settings modules (KCM)
set_icon "$ORIZON_ICON_BLUETOOTH"   bluedevil.desktop           kcm_bluetooth.desktop
set_icon "$ORIZON_ICON_NETWORK"     kcm_networkmanagement.desktop plasma-nm.desktop
set_icon "$ORIZON_ICON_DISPLAY"     kcm_kscreen.desktop          kcm_displayandmonitor.desktop
set_icon "$ORIZON_ICON_INFO"        kcm_about-distro.desktop     kcm_aboutsystem.desktop

# Trash bin — embed into all required hicolor sizes
for size in 32x32 48x48 128x128; do
    mkdir -p "$HOME/.local/share/icons/hicolor/$size/places"
    if [ -f "$ORIZON_ICON_TRASHBIN" ]; then
        cp "$ORIZON_ICON_TRASHBIN" \
            "$HOME/.local/share/icons/hicolor/$size/places/user-trash.png"
        cp "${ORIZON_ICON_TRASHBIN_FULL}" \
            "$HOME/.local/share/icons/hicolor/$size/places/user-trash-full.png" 2>/dev/null || \
        cp "$ORIZON_ICON_TRASHBIN" \
            "$HOME/.local/share/icons/hicolor/$size/places/user-trash-full.png"
    fi
done

# Refresh .desktop database
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true

echo -e "${GREEN}  ✓ Done${NC}"

