#!/bin/bash
# orizon-theme-watcher — runs in the background of the session. When a global theme of ORIZON is chosen in System Settings
# (Appearance → Global Theme), the system applies colours, icons, Plasma style ... itself; this watcher adds what is
# ORIZON's own ("About this system", the Start logo of the KDE launcher, the lock screen) by running  orizon-theme.sh --extras <mode>.
# It never restarts anything. The theme state file ($HOME/.config/orizon-theme-state) says which theme was applied last, so
# nothing is done twice (orizon-theme.sh writes it BEFORE it changes kdeglobals).
THEME_SH="$(dirname "$(readlink -f "$0")")/orizon-theme.sh"
STATE="$HOME/.config/orizon-theme-state"
KDEGLOBALS="$HOME/.config/kdeglobals"
LOG="$HOME/.config/orizon-theme-apply.log"
log() { echo "[$(date '+%F %T')] watcher: $*" >> "$LOG" 2>/dev/null; }

mode_of() {
    case "$1" in
        com.orizon.orizon-dark) echo dark ;; com.orizon.orizon-light) echo light ;; com.orizon.orizon-twilight) echo twilight ;;
    esac
}
current() { kreadconfig5 --file kdeglobals --group KDE --key LookAndFeelPackage 2>/dev/null; }

# The ORIZON logo of "About this system" follows the REAL colours of the windows (white on a dark scheme, black on a light one),
# whatever theme is chosen and however it was applied.
logo_sync() {
    local bg r g b l want f cur
    bg="$(kreadconfig5 --file kdeglobals --group 'Colors:Window' --key BackgroundNormal 2>/dev/null)"
    [ -n "$bg" ] || return 0
    IFS=, read -r r g b <<< "$bg"
    case "$r$g$b" in *[!0-9]*|"") return 0 ;; esac
    l=$(( (r * 299 + g * 587 + b * 114) / 1000 ))
    want=black; [ "$l" -lt 128 ] && want=white
    f="/usr/share/pixmaps/orizon/orizon-about-$want.png"
    [ -f "$f" ] || f="/usr/share/pixmaps/orizon/orizon-logo-$want.png"
    [ -f "$f" ] || return 0
    cur="$(kreadconfig5 --file kcm-about-distrorc --group General --key LogoPath 2>/dev/null)"
    [ "$cur" = "$f" ] && return 0
    kwriteconfig5 --file kcm-about-distrorc --group General --key LogoPath "$f" 2>/dev/null
    kwriteconfig5 --file kcm-about-distrorc --group General --key Website "https://freesof.ru/orizon-os" 2>/dev/null
    log "About logo: $want"
}

# The lock screen is always the ORIZON one: the ORIZON copy of the theme that is set (a stock Breeze theme chosen in System
# Settings gets the lock screen of its ORIZON copy too).
lock_sync() {
    local cur want have
    cur="$(current)"
    case "$cur" in
        org.kde.breezedark.desktop|com.orizon.orizon-dark)         want=com.orizon.orizon-dark ;;
        org.kde.breezetwilight.desktop|com.orizon.orizon-twilight) want=com.orizon.orizon-twilight ;;
        org.kde.breeze.desktop|com.orizon.orizon-light)            want=com.orizon.orizon-light ;;
        *) return 0 ;;
    esac
    [ -d "/usr/share/plasma/look-and-feel/$want/contents/lockscreen" ] || return 0
    have="$(kreadconfig5 --file kscreenlockerrc --group Greeter --key Theme 2>/dev/null)"
    [ "$have" = "$want" ] && return 0
    kwriteconfig5 --file kscreenlockerrc --group Greeter --key Theme "$want" 2>/dev/null
    log "lock screen: $want"
}

check() {
    local cur mode
    logo_sync
    lock_sync
    cur="$(current)"; mode="$(mode_of "$cur")"
    [ -n "$mode" ] || return 0                                   # not one of ours
    [ "$cur" = "$(cat "$STATE" 2>/dev/null)" ] && return 0       # already applied
    echo "$cur" > "$STATE"
    log "System Settings chose $cur: running the extras for $mode"
    bash "$THEME_SH" --extras "$mode" >/dev/null 2>&1 || log "extras for $mode failed"
}

# the state file of a fresh login: the theme that is set now counts as applied
[ -f "$STATE" ] || current > "$STATE" 2>/dev/null
logo_sync; lock_sync                                              # at every login: the logo and the lock screen are right
# once per user: the splash screen that came with the stock Breeze theme becomes the ORIZON one; a later choice is the user's
if [ ! -f "$HOME/.config/orizon-splash-migrated" ]; then
    if [ -d /usr/share/plasma/look-and-feel/com.orizon.splash ]; then
        case "$(kreadconfig5 --file ksplashrc --group KSplash --key Theme 2>/dev/null)" in
            ""|org.kde.breeze.desktop|org.kde.breezedark.desktop|org.kde.breezetwilight.desktop|com.orizon.orizon-light|com.orizon.orizon-dark|com.orizon.orizon-twilight)
                kwriteconfig5 --file ksplashrc --group KSplash --key Engine KSplashQML
                kwriteconfig5 --file ksplashrc --group KSplash --key Theme com.orizon.splash ;;
        esac
    fi
    : > "$HOME/.config/orizon-splash-migrated"
fi

if command -v inotifywait >/dev/null 2>&1; then
    # wait for the changes of kdeglobals; a short quiet time first (a theme change writes the file many times)
    while inotifywait -qq -e close_write,moved_to,create --include 'kdeglobals' "$(dirname "$KDEGLOBALS")" 2>/dev/null; do
        sleep 3
        check
    done
fi
# no inotifywait, or it stopped: look every 5 seconds
while true; do check; sleep 5; done
