#!/bin/bash
# Virtual desktops, the Windows way:   orizon-desktops add      (Win+Ctrl+D: a new desktop, and go to it)
#                                      orizon-desktops remove   (Win+Ctrl+F4: close the current desktop; the last one stays)
QD="$(command -v qdbus || command -v qdbus-qt5)"
[ -n "$QD" ] || { echo "qdbus not found" >&2; exit 1; }
VDM="org.kde.KWin /VirtualDesktopManager org.kde.KWin.VirtualDesktopManager"
count=$($QD $VDM.count 2>/dev/null); count=${count:-1}
case "$1" in
    add)
        n=$((count + 1))
        $QD $VDM.createDesktop "$count" "Desktop $n" >/dev/null 2>&1
        $QD org.kde.KWin /KWin org.kde.KWin.setCurrentDesktop "$n" >/dev/null 2>&1
        ;;
    remove)
        [ "$count" -le 1 ] && exit 0
        id=$($QD $VDM.current 2>/dev/null)
        [ -n "$id" ] && $QD $VDM.removeDesktop "$id" >/dev/null 2>&1
        ;;
    *)  echo "Usage: orizon-desktops add|remove" >&2; exit 1 ;;
esac
