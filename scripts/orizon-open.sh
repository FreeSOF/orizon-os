#!/bin/sh
# ============================================================
#  orizon-open — open a folder, a file or a web link with the user's DEFAULT application
#
#      orizon-open /home/me/Documents      the default file manager
#      orizon-open https://freesof.ru      the default browser
#      orizon-open ~/Pictures/photo.png    the default viewer
#
#  A folder opens in the file manager chosen in System Settings → Default Applications → File Manager.
#  Used by the start menu and the search. Several ways are tried one after another, because
#  each of them is missing or silent on some systems; what happened goes to
#  ~/.cache/orizon/open.log so that a failure can be looked at.
# ============================================================
t="$1"
[ -n "$t" ] || exit 1

# ~ and ~/x
case "$t" in
    "~")   t="$HOME" ;;
    "~/"*) t="$HOME/${t#\~/}" ;;
esac
# the folder is created when it is one of the standard ones that does not exist yet
case "$t" in
    /*) [ -e "$t" ] || { case "$t" in "$HOME"/*) mkdir -p "$t" 2>/dev/null ;; esac; } ;;
esac

log="${XDG_CACHE_HOME:-$HOME/.cache}/orizon/open.log"
mkdir -p "$(dirname "$log")" 2>/dev/null
note() { printf '%s  %s  %s\n' "$(date '+%F %T')" "$1" "$t" >> "$log" 2>/dev/null; }

try() {                       # try <command...>: run it if it exists; success = exit status 0
    command -v "$1" >/dev/null 2>&1 || return 1
    "$@" >/dev/null 2>&1 &
    pid=$!
    sleep 0.4
    if kill -0 "$pid" 2>/dev/null; then note "$1: started"; return 0; fi     # still running: it opened something
    wait "$pid"; rc=$?
    [ "$rc" -eq 0 ] && { note "$1: ok"; return 0; }
    note "$1: failed ($rc)"; return 1
}

# ── a folder: the file manager chosen in System Settings → Default Applications → File Manager ──
# KDE keeps that choice as the application registered for folders (inode/directory) in mimeapps.list.
# It is read here and that application is started directly with the folder, so the choice is followed
# exactly (kioclient5 below stays as the way for everything else, and as the fallback).
cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}"
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"

# the path of the .desktop file with this id (user's, then the system ones, Flatpak and Snap included)
desktop_path() {
    for d in "$data_home/applications" /usr/local/share/applications /usr/share/applications \
             "$data_home/flatpak/exports/share/applications" /var/lib/flatpak/exports/share/applications \
             /var/lib/snapd/desktop/applications; do
        [ -r "$d/$1" ] && { printf '%s' "$d/$1"; return 0; }
    done
    old_ifs="$IFS"; IFS=:
    for d in ${XDG_DATA_DIRS:-}; do
        [ -n "$d" ] && [ -r "$d/applications/$1" ] && { IFS="$old_ifs"; printf '%s' "$d/applications/$1"; return 0; }
    done
    IFS="$old_ifs"
    return 1
}

# the id of the default file manager: the first listed one that is installed, in the order of the XDG files
default_fm_id() {
    for f in "$cfg_home/mimeapps.list" "$data_home/applications/mimeapps.list" /etc/xdg/mimeapps.list \
             /usr/local/share/applications/mimeapps.list /usr/share/applications/mimeapps.list; do
        [ -r "$f" ] || continue
        ids=$(awk '/^\[/ { s = ($0 == "[Default Applications]") } s && index($0, "inode/directory=") == 1 { sub(/^[^=]*=/, ""); print; exit }' "$f" | tr -d '\r')
        old_ifs="$IFS"; IFS=';'
        for id in $ids; do
            IFS="$old_ifs"
            [ -n "$id" ] && desktop_path "$id" >/dev/null && { printf '%s' "$id"; return 0; }
            IFS=';'
        done
        IFS="$old_ifs"
    done
    return 1
}

if [ -d "$t" ]; then
    fm_id=$(default_fm_id)
    if [ -n "$fm_id" ]; then
        fm_path=$(desktop_path "$fm_id")
        note "default file manager: $fm_id"
        try gio launch "$fm_path" "$t" && exit 0
        try gtk-launch "$fm_id" "$t" && exit 0
    else
        note "no file manager is set for folders: the system way"
    fi
fi

# KDE's own way (the application set in System Settings → Default Applications)
try kioclient5 exec "$t" && exit 0
try kde-open5 "$t" && exit 0
try xdg-open "$t" && exit 0
try gio open "$t" && exit 0
try gnome-open "$t" && exit 0

# nothing worked: a web link goes to any browser that is installed, a folder to any file manager
case "$t" in
    http://*|https://*|www.*)
        for b in firefox google-chrome google-chrome-stable chromium chromium-browser brave-browser yandex-browser opera microsoft-edge vivaldi; do
            try "$b" "$t" && exit 0
        done ;;
    *)
        if [ -d "$t" ]; then
            for fm in dolphin nautilus thunar pcmanfm nemo caja; do try "$fm" "$t" && exit 0; done
        fi ;;
esac
note "nothing could open it"
exit 1
