#!/bin/bash
# ============================================================
#  orizon-xembed-proxy — icons of older applications in the ORIZON tray
#
#  Steam, Wine programs and other apps that were written for the classic
#  "XEmbed" system tray cannot talk to a modern tray directly. Plasma ships a
#  small bridge, xembedsniproxy, that turns each of their icons into a
#  StatusNotifier item, which the ORIZON App Tray then lists like any other.
#  This launcher starts it at login if it is not running yet.
# ============================================================
pgrep -x xembedsniproxy >/dev/null 2>&1 && exit 0

for bin in "$(command -v xembedsniproxy 2>/dev/null)" /usr/bin/xembedsniproxy /usr/libexec/xembedsniproxy /usr/lib/*/libexec/xembedsniproxy /usr/lib/libexec/xembedsniproxy; do
    if [ -n "$bin" ] && [ -x "$bin" ]; then
        exec "$bin"
    fi
done
exit 0
