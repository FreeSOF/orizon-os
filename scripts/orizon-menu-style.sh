#!/bin/bash
# orizon-menu-style — ORIZON's own context menus (the "orizon" Qt style): check, repair, switch off.
#   orizon-menu-style            repairs: builds the style if it is missing and switches it on for everything
#   orizon-menu-style --status   shows what is wrong, if anything
#   orizon-menu-style --off      back to the plain KDE (Breeze) menus
# The menus are drawn by a Qt style plug-in. If you see the plain KDE menu, one of three things is missing: the plug-in
# (it is built from /opt/orizon/orizon-style), the setting "widgetStyle=orizon", or a new login after the change.
G='\033[0;32m'; R='\033[0;31m'; Y='\033[1;33m'; N='\033[0m'
SRC="${ORIZON_STYLE_SRC:-/opt/orizon/orizon-style}"
ENVF=/etc/xdg/plasma-workspace/env/orizon-style.sh
TARGET_USER="${SUDO_USER:-$(id -un)}"
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

plugin_path() { find /usr/lib /usr/lib64 -name liborizonstyle.so -path '*styles*' 2>/dev/null | head -1; }

status() {
    local ok=1 p ws1 ws2
    p="$(plugin_path)"
    if [ -n "$p" ]; then echo -e "${G}✓${N} style plug-in: $p"; else echo -e "${R}✗${N} style plug-in is NOT installed"; ok=0; fi
    ws1="$(runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" kreadconfig5 --file kdeglobals --group KDE --key widgetStyle 2>/dev/null)"
    ws2="$(runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" kreadconfig5 --file kdeglobals --group General --key widgetStyle 2>/dev/null)"
    if [ "$ws1" = orizon ]; then echo -e "${G}✓${N} [KDE] widgetStyle=orizon"; else echo -e "${R}✗${N} [KDE] widgetStyle=${ws1:-<empty>}"; ok=0; fi
    [ "$ws2" = orizon ] && echo -e "${G}✓${N} [General] widgetStyle=orizon" || echo -e "${Y}·${N} [General] widgetStyle=${ws2:-<empty>}"
    if [ -f "$ENVF" ]; then echo -e "${G}✓${N} $ENVF (QT_STYLE_OVERRIDE for the session)"; else echo -e "${R}✗${N} $ENVF is missing"; ok=0; fi
    if [ -n "${QT_STYLE_OVERRIDE:-}" ]; then echo "  this shell: QT_STYLE_OVERRIDE=$QT_STYLE_OVERRIDE"; fi
    # does Qt really load it? (the plug-in file can exist and still fail to load: a missing library, another Qt version)
    if [ -n "$p" ]; then
        local miss; miss="$(ldd "$p" 2>/dev/null | grep 'not found')"
        if [ -n "$miss" ]; then echo -e "${R}✗${N} the plug-in needs libraries that are missing:"; echo "$miss" | sed 's/^/    /'; ok=0; fi
        if command -v kdialog >/dev/null 2>&1; then
            local t; t="$(QT_DEBUG_PLUGINS=1 QT_STYLE_OVERRIDE=orizon QT_QPA_PLATFORM=offscreen timeout 10 kdialog --passivepopup x 1 2>&1 | grep -iE 'orizon')"
            if echo "$t" | grep -qiE 'cannot load|undefined symbol|failed|incompatible|mismatch'; then
                echo -e "${R}✗${N} Qt could not load the style:"; echo "$t" | grep -iE 'cannot load|undefined symbol|failed|incompatible|mismatch' | head -4 | sed 's/^/    /'; ok=0
            elif echo "$t" | grep -qi 'keys'; then
                echo -e "${G}✓${N} Qt finds and loads the style"
            else
                echo -e "${Y}·${N} the load test gave nothing to show (kdialog output was empty)"
            fi
        fi
    fi
    if [ "$ok" = 1 ]; then echo -e "${G}All set.${N} If the menus are still the plain ones: log out and log in again."; else echo -e "${Y}Run:  sudo orizon-menu-style${N}"; fi
    return $((1 - ok))
}

activate() {
    local p; p="$(plugin_path)"
    [ -n "$p" ] || { echo -e "${R}The style plug-in is not installed.${N}"; return 1; }
    mkdir -p "$(dirname "$ENVF")"
    cat > "$ENVF" << 'EOT'
# ORIZON: the context menus are drawn by the "orizon" Qt style (a plug-in on top of Breeze)
if find /usr/lib /usr/lib64 -name liborizonstyle.so -path '*styles*' 2>/dev/null | grep -q .; then
    export QT_STYLE_OVERRIDE=orizon
fi
EOT
    chmod 644 "$ENVF"
    for g in KDE General; do
        runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" kwriteconfig5 --file kdeglobals --group "$g" --key widgetStyle orizon 2>/dev/null
    done
    sed -i 's/^widgetStyle=.*/widgetStyle=orizon/' /usr/share/plasma/look-and-feel/com.orizon.*/contents/defaults 2>/dev/null || true
    echo -e "${G}ORIZON menu style is on.${N} Log out and log in again for the whole session to use it."
}

build() {
    [ "$EUID" -eq 0 ] || exec sudo "$0" "$@"
    [ -d "$SRC" ] || { echo -e "${R}No sources in $SRC${N}"; return 1; }
    export DEBIAN_FRONTEND=noninteractive
    apt-get install -y -qq qtbase5-dev libqt5svg5-dev cmake g++ make >/dev/null 2>&1 || apt-get install -y qtbase5-dev libqt5svg5-dev cmake g++ make
    local plug b; b="$(mktemp -d)"
    plug="$(qmake -query QT_INSTALL_PLUGINS 2>/dev/null || qmake-qt5 -query QT_INSTALL_PLUGINS 2>/dev/null)"
    if [ ! -d "$plug" ]; then plug="$(dirname "$(find /usr/lib -type d -path '*qt5/plugins/platforms' 2>/dev/null | head -1)")"; fi
    [ -d "$plug" ] || { echo -e "${R}Qt plug-in folder not found${N}"; return 1; }
    echo "Building the style (about a minute)..."
    if cmake -S "$SRC" -B "$b" -DCMAKE_BUILD_TYPE=Release >"$b/cmake.log" 2>&1 && make -C "$b" -j"$(nproc)" >"$b/make.log" 2>&1; then
        mkdir -p "$plug/styles"; install -m 755 "$b/liborizonstyle.so" "$plug/styles/liborizonstyle.so"
        echo "Installed: $plug/styles/liborizonstyle.so"
    else
        echo -e "${R}Build failed:${N}"; grep -hE "error|Error" "$b"/*.log | head -8; rm -rf "$b"; return 1
    fi
    rm -rf "$b"
}

case "${1:-}" in
    --status) status ;;
    --off)
        [ "$EUID" -eq 0 ] || exec sudo "$0" "$@"
        rm -f "$ENVF"
        for g in KDE General; do runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" kwriteconfig5 --file kdeglobals --group "$g" --key widgetStyle Breeze 2>/dev/null; done
        sed -i 's/^widgetStyle=.*/widgetStyle=Breeze/' /usr/share/plasma/look-and-feel/com.orizon.*/contents/defaults 2>/dev/null || true
        echo "Off. Log out and log in again." ;;
    *)
        [ "$EUID" -eq 0 ] || exec sudo "$0" "$@"
        [ -n "$(plugin_path)" ] || build || exit 1
        activate && status ;;
esac
