#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════
#  orizon-theme — the ORIZON global themes (Dark, Light, Twilight) = the stock KDE Breeze themes (Breeze Dark, Breeze,
#  Breeze Twilight) with ORIZON's icons, wallpaper, splash, lock screen and taskbar (see orizon-breeze-themes.sh).
#
#    orizon-theme dark | light | twilight     apply a theme
#    orizon-theme --extras <mode>             only what System Settings does not do itself (the watcher uses this)
#    orizon-theme --status                    what is set right now, and what is missing
#
#  THE RULE: this script NEVER stops, kills or restarts the Plasma shell (plasmashell) and never edits its configuration
#  files while it runs. Everything is applied live, the way System Settings does it (plasma-apply-*, the Plasma scripting
#  console, D-Bus notifications). The old script quit the shell and started it again: when the shell did not come back
#  (a crash right after the start, a second application started by the watcher...) the screen stayed black until a reboot.
#  Without a restart that cannot happen. Programs that are already open take the new look when they are restarted.
# ═══════════════════════════════════════════════════════════════════════════

G='\033[0;32m'; R='\033[0;31m'; Y='\033[1;33m'; C='\033[0;36m'; B='\033[1m'; N='\033[0m'

SELF="$(readlink -f "$0")"
ORIZON_DIR="$(dirname "$(dirname "$SELF")")"
LOG="$HOME/.config/orizon-theme-apply.log"
STATE="$HOME/.config/orizon-theme-state"
mkdir -p "$HOME/.config" "$HOME/.cache" "$HOME/.local/share/color-schemes"

alog() { echo "[$(date '+%F %T')] $*" >> "$LOG" 2>/dev/null; }
step() { echo -e "${C}[$1]${N} $2"; }
ok()   { echo -e "${G}    ✓ $1${N}"; }
warn() { echo -e "${Y}    ! $1${N}"; alog "WARN: $1"; }

# the D-Bus tool is "qdbus" or, on Debian, "qdbus-qt5"
qd() {
    if command -v qdbus >/dev/null 2>&1; then qdbus "$@"
    elif command -v qdbus-qt5 >/dev/null 2>&1; then qdbus-qt5 "$@"
    else return 127; fi
}
# is a Plasma shell running that answers? (not so in a text console: then only the configuration is written)
shell_up() { qd org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; }
cfg_get() { kreadconfig5 --file "$1" --group "$2" --key "$3" 2>/dev/null; }
cfg_set() { kwriteconfig5 --file "$1" --group "$2" --key "$3" "$4" 2>/dev/null; }
# first existing file/folder of a list
first_of() { local p; for p in "$@"; do [ -e "$p" ] && { echo "$p"; return 0; }; done; return 1; }

# ── the three themes: Breeze Dark / Breeze / Breeze Twilight ──
mode_settings() {
    case "$1" in
        dark)
            NAME="Dark";     LAF="com.orizon.orizon-dark";    SCHEME="BreezeDark"; ICONS="ORIZON-Dark"
            PLASMA="breeze-dark"; LOGO="white" ;;
        twilight)
            NAME="Twilight"; LAF="com.orizon.orizon-twilight"; SCHEME="BreezeLight"; ICONS="ORIZON-Light"
            PLASMA="breeze-dark"; LOGO="black" ;;      # light applications, dark panel
        light)
            NAME="Light";    LAF="com.orizon.orizon-light";       SCHEME="BreezeLight"; ICONS="ORIZON-Light"
            PLASMA="default";     LOGO="black" ;;
        *) return 1 ;;
    esac
    # an installation without the ORIZON icon themes: plain ePapirus
    [ -d "/usr/share/icons/$ICONS" ] || case "$ICONS" in ORIZON-Dark) ICONS="ePapirus-Dark" ;; *) ICONS="ePapirus" ;; esac
    return 0
}

status() {
    echo -e "${B}ORIZON theme — what is set now${N}"
    local laf scheme icons plasma ws
    laf="$(cfg_get kdeglobals KDE LookAndFeelPackage)"; scheme="$(cfg_get kdeglobals General ColorScheme)"
    icons="$(cfg_get kdeglobals Icons Theme)";          plasma="$(cfg_get plasmarc Theme name)"
    ws="$(cfg_get kdeglobals KDE widgetStyle)"
    echo "  global theme : ${laf:-?}"; echo "  colour scheme: ${scheme:-?}"; echo "  icon theme   : ${icons:-?}"
    echo "  Plasma style : ${plasma:-?}"; echo "  widget style : ${ws:-?}"
    echo "  Plasma shell : $(shell_up && echo running || echo 'not running / no session')"
    echo -e "${B}Checks${N}"
    local m bad=0
    for m in dark light twilight; do
        mode_settings "$m"
        first_of "/usr/share/color-schemes/$SCHEME.colors" >/dev/null || { echo -e "  ${R}✗${N} colour scheme $SCHEME missing"; bad=1; }
        [ -d "/usr/share/plasma/look-and-feel/$LAF" ] || { echo -e "  ${R}✗${N} global theme $LAF is not installed (plasma-workspace)"; bad=1; }
        [ -d "/usr/share/icons/$ICONS" ] || { echo -e "  ${R}✗${N} icon theme $ICONS missing"; bad=1; }
    done
    [ "$bad" = 0 ] && echo -e "  ${G}✓ everything the three Breeze-based themes need is installed${N}"
    echo "  log: $LOG"
}

# ── pieces ──

apply_colors() {            # colour scheme: plasma-apply-colorscheme tells every running program
    step "1" "Colour scheme $SCHEME"
    first_of "/usr/share/color-schemes/$SCHEME.colors" >/dev/null || warn "the file $SCHEME.colors was not found"
    if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
        plasma-apply-colorscheme "$SCHEME" >/dev/null 2>&1 || { cfg_set kdeglobals General ColorScheme "$SCHEME"; warn "plasma-apply-colorscheme failed: the scheme is set in the configuration only"; }
    else
        cfg_set kdeglobals General ColorScheme "$SCHEME"
    fi
    ok "done"
}

apply_icons() {             # icon theme + the font; the programs are told through KGlobalSettings
    step "2" "Icons $ICONS and fonts"
    cfg_set kdeglobals Icons Theme "$ICONS"
    local font pt
    if [ "$(fc-match -f '%{family}' Ubuntu 2>/dev/null | cut -d, -f1)" = "Ubuntu" ]; then font="Ubuntu"; pt=11; else font="Noto Sans"; pt=10; fi
    cfg_set kdeglobals General font "$font,$pt,-1,5,50,0,0,0,0,0"
    cfg_set kdeglobals General fixed "JetBrains Mono,11,-1,5,50,0,0,0,0,0"
    rm -f "$HOME/.cache/icon-cache.kcache" 2>/dev/null
    kbuildsycoca5 >/dev/null 2>&1 || true
    qd org.kde.KGlobalSettings /KGlobalSettings org.kde.KGlobalSettings.notifyChange 4 0 >/dev/null 2>&1   # 4 = the icons changed
    ok "done"
}

apply_widget_style() {      # Breeze, with ORIZON's rounded menus on top ("orizon" style) when its plug-in is installed
    local ws="Breeze"
    find /usr/lib /usr/lib64 -name liborizonstyle.so -path '*styles*' 2>/dev/null | grep -q . && ws="orizon"
    step "3" "Widget style ($ws)"
    local before; before="$(cfg_get kdeglobals KDE widgetStyle)"
    cfg_set kdeglobals KDE widgetStyle "$ws"; cfg_set kdeglobals General widgetStyle "$ws"
    [ "$before" != "$ws" ] && qd org.kde.KGlobalSettings /KGlobalSettings org.kde.KGlobalSettings.notifyChange 2 0 >/dev/null 2>&1   # 2 = the style changed
    ok "done"
}

apply_plasma_style() {      # what colours the panel and the shell's popups — live, no restart
    step "4" "Plasma style $PLASMA"
    if command -v plasma-apply-desktoptheme >/dev/null 2>&1; then
        plasma-apply-desktoptheme "$PLASMA" >/dev/null 2>&1 || warn "plasma-apply-desktoptheme failed"
    fi
    cfg_set plasmarc Theme name "$PLASMA"
    shell_up && qd org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.refreshCurrentShell >/dev/null 2>&1
    ok "done"
}

apply_global_marker() {     # the "global theme" entry of System Settings; the watcher is told first (no second application)
    echo "$LAF" > "$STATE" 2>/dev/null
    cfg_set kdeglobals KDE LookAndFeelPackage "$LAF"
}

apply_window_decoration() { # Breeze with rounded corners and large buttons; KWin is only told if something changed
    step "5" "Window decoration"
    local changed=0 cur
    set_if() {   # file group key value
        cur="$(cfg_get "$1" "$2" "$3")"
        [ "$cur" = "$4" ] || { cfg_set "$1" "$2" "$3" "$4"; changed=1; }
    }
    set_if kwinrc org.kde.kdecoration2 library "org.kde.breeze"
    set_if kwinrc org.kde.kdecoration2 theme "Breeze"
    set_if kwinrc org.kde.kdecoration2 ButtonsOnLeft "MF"
    set_if kwinrc org.kde.kdecoration2 ButtonsOnRight "IAX"
    set_if breezerc Windeco ButtonSize 3
    set_if breezerc Windeco DrawBorderOnMaximizedWindows false
    set_if breezerc Windeco CornerRadius 6
    [ "$changed" = 1 ] && qd org.kde.KWin /KWin reconfigure >/dev/null 2>&1
    ok "done"
}

apply_wallpaper() {         # the wallpaper of every desktop, through the running shell
    step "6" "Wallpaper"
    local wp; wp="$(first_of /usr/share/backgrounds/orizon/orizon-default.png /usr/share/backgrounds/orizon/orizon-default.jpg "$ORIZON_DIR/wallpapers/orizon-default.png")"
    if [ -z "$wp" ]; then warn "the wallpaper orizon-default was not found"; return; fi
    if shell_up; then
        qd org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
            var ds = desktops();
            for (var i = 0; i < ds.length; i++) {
                ds[i].wallpaperPlugin = 'org.kde.image';
                ds[i].currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];
                ds[i].writeConfig('Image', 'file://$wp');
            }" >/dev/null 2>&1
    fi
    command -v plasma-apply-wallpaperimage >/dev/null 2>&1 && plasma-apply-wallpaperimage "$wp" >/dev/null 2>&1
    ok "done"
}

apply_panel() {             # the height of the panels (live, through the shell's scripting)
    step "7" "Panel"
    if shell_up; then
        qd org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
            var ps = panels();
            for (var i = 0; i < ps.length; i++) { if (ps[i].height != 44) ps[i].height = 44; }" >/dev/null 2>&1
    fi
    ok "done"
}

apply_about_and_lock() {    # "About this system" and the lock screen
    step "8" "About this system, lock screen"
    local logo="/usr/share/pixmaps/orizon/orizon-about-$LOGO.png"          # the smaller one made for "About this system"
    [ -f "$logo" ] || logo="/usr/share/pixmaps/orizon/orizon-logo-$LOGO.png"
    [ -f "$logo" ] || logo="$(first_of /usr/share/pixmaps/orizon/orizon-logo-mono.png /usr/share/pixmaps/orizon/orizon-logo.png)"
    printf '[General]\nLogoPath=%s\nWebsite=https://freesof.ru/orizon-os\n' "$logo" > "$HOME/.config/kcm-about-distrorc"
    cfg_set kscreenlockerrc Greeter Theme "$LAF"
    # the splash screen: the same "Orizon" one for all three themes (the stock Breeze splash stays a choice of the user)
    if [ -d /usr/share/plasma/look-and-feel/com.orizon.splash ]; then
        cfg_set ksplashrc KSplash Engine "KSplashQML"; cfg_set ksplashrc KSplash Theme "com.orizon.splash"
    fi
    # the KDE "Application Launcher" (Kickoff), if the user has put one on a panel: the ORIZON logo that fits the panel
    local klogo="/usr/share/pixmaps/orizon/orizon-logo-black.png"
    [ "$PLASMA" = "breeze-dark" ] && klogo="/usr/share/pixmaps/orizon/orizon-logo-white.png"      # dark panel: the white logo
    if shell_up && [ -f "$klogo" ]; then
        qd org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
            var ws = widgets();
            for (var j = 0; j < ws.length; j++) {
                var w = ws[j];
                if (w.type === 'org.kde.plasma.kickoff' || w.type === 'org.kde.plasma.kicker' || w.type === 'org.kde.plasma.simplemenu') {
                    w.currentConfigGroup = ['General'];
                    w.writeConfig('icon', '$klogo');
                    w.reloadConfig();
                }
            }" >/dev/null 2>&1
    fi
    local lw; lw="$(first_of /usr/share/backgrounds/orizon/lake.png /usr/share/backgrounds/orizon/orizon-default.png)"
    [ -n "$lw" ] && kwriteconfig5 --file kscreenlockerrc --group "Greeter/Wallpaper/org.kde.image/General" --key Image "file://$lw" 2>/dev/null
    ok "done"
}

# ── main ──
case "${1:-}" in
    --status|status) status; exit 0 ;;
    --extras)  EXTRAS=1; MODE="${2:-}" ;;
    -h|--help|"") echo "orizon-theme dark | light | twilight   (or --status, --extras <mode>)"; exit 0 ;;
    *) EXTRAS=0; MODE="$1" ;;
esac
mode_settings "$MODE" || { echo -e "${R}Unknown theme '$MODE'. Use: dark, light, twilight.${N}"; exit 1; }

# one application at a time; the lock is held only while this script runs (it starts no long-lived program)
exec 9>"$HOME/.cache/orizon-theme-apply.lock"
if ! flock -w 60 9; then echo -e "${R}Another theme application is running (lock: $HOME/.cache/orizon-theme-apply.lock).${N}" >&2; exit 1; fi

echo -e "${C}${B}ORIZON — applying the $NAME theme${N}\n"
alog "apply: $MODE (extras only: ${EXTRAS})"

if [ "$EXTRAS" = 1 ]; then
    # System Settings already applied the global theme (colours, icons, Plasma style ...); the rest is ORIZON's
    apply_widget_style
    apply_about_and_lock
else
    apply_global_marker       # first: the watcher must not see this change as a new request
    apply_colors
    apply_icons
    apply_widget_style
    apply_plasma_style
    apply_window_decoration
    apply_wallpaper
    apply_panel
    apply_about_and_lock
fi
alog "done: $MODE"

echo
echo -e "${G}${B}The $NAME theme is applied.${N}"
shell_up || echo "(No running Plasma shell here: the panel and the wallpaper will have the new theme at the next login.)"
echo "Programs that are already open take the new look when they are restarted."
exit 0
