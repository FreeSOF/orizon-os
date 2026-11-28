#!/bin/bash
# ============================================================
#  ORIZON - New monitors "just work", like on Windows
#
#  Plasma treats every extra monitor like a separate computer: a bare
#  desktop with the default wallpaper and no taskbar. This script makes
#  each connected monitor look like the main one:
#
#    * the ORIZON taskbar (same widgets, same order, same Start icon)
#    * the SAME WALLPAPER as the main monitor, kept in sync automatically
#      (opt out: MIRROR_WALLPAPER=0 in ~/.config/orizon-multimonitor.conf)
#
#  Runs once at login and again whenever monitors are plugged in or out.
#  Idempotent: screens that already have a panel are skipped,
#  and a panel Plasma restores for a re-connected monitor is not duplicated.
# ============================================================

read -r -d '' SETUP_JS << 'JSEOF'
// 1) never two bottom panels on one screen (Plasma may have restored the old one
//    while we were creating a new one)
var seenScreens = {};
var all = panels();
for (var a = 0; a < all.length; a++) {
    var q = all[a];
    if (q.screen < 0 || q.location !== 'bottom') continue;
    if (seenScreens[q.screen]) { q.remove(); } else { seenScreens[q.screen] = true; }
}

// 2) a panel on every screen that has none
var haveScreens = {};
var ps = panels();
var iconPath = '';
for (var i = 0; i < ps.length; i++) {
    haveScreens[ps[i].screen] = true;
    if (!iconPath) {
        var ws = ps[i].widgets();
        for (var j = 0; j < ws.length; j++) {
            if (ws[j].type === 'org.kde.plasma.kickoff') {
                ws[j].currentConfigGroup = ['General'];
                iconPath = ws[j].readConfig('icon', '');
                break;
            }
        }
    }
}
for (var s = 0; s < screenCount; s++) {
    if (haveScreens[s]) continue;
    var panel = new Panel;
    panel.screen = s;
    panel.height = 44;
    panel.location = 'bottom';
    panel.alignment = 'center';
    panel.hiding = 'none';
    panel.floating = 1;
    var orizonStart = panel.addWidget('com.orizon.startmenu');
    orizonStart.globalShortcut = 'Alt+F1';

    // ORIZON search: next to Start, like in Windows
    var sr = panel.addWidget('com.orizon.search');
    sr.globalShortcut = 'Meta+S';
    var tasks = panel.addWidget('org.kde.plasma.icontasks');
    tasks.currentConfigGroup = ['Configuration', 'General'];
    tasks.writeConfig('showOnlyCurrentDesktop', true);
    tasks.writeConfig('groupingStrategy', 1);
    panel.addWidget('org.kde.plasma.marginsseparator');
    panel.addWidget('com.orizon.weather');
    panel.addWidget('com.orizon.apptray');
    panel.addWidget('com.orizon.language');
    panel.addWidget('com.orizon.tray');
    panel.addWidget('com.orizon.clock');
    panel.addWidget('com.orizon.notifications');
    panel.addWidget('com.orizon.showdesktop');
}
JSEOF

# Wallpaper: every extra monitor shows exactly the wallpaper of the main one. Runs on every
# cycle, but only writes when something differs, so it costs next to nothing — and a
# wallpaper changed on the main monitor follows to the others within seconds.
read -r -d '' WALLPAPER_JS << 'JSEOF'
var ds = desktops();
var main = null;
for (var k = 0; k < ds.length; k++) {
    if (ds[k].screen >= 0 && (main === null || ds[k].screen < main.screen)) main = ds[k];
}
if (main !== null) {
    var plugin = main.wallpaperPlugin || 'org.kde.image';
    var keys = ['Image', 'FillMode', 'Color', 'SlidePaths', 'SlideInterval', 'SlideshowMode'];
    main.currentConfigGroup = ['Wallpaper', plugin, 'General'];
    var want = {};
    for (var n = 0; n < keys.length; n++) want[keys[n]] = main.readConfig(keys[n], '');
    if (want['Image'] || want['SlidePaths']) {
        for (var m = 0; m < ds.length; m++) {
            var d = ds[m];
            if (d === main || d.screen < 0) continue;
            var changed = false;
            if (d.wallpaperPlugin !== plugin) { d.wallpaperPlugin = plugin; changed = true; }
            d.currentConfigGroup = ['Wallpaper', plugin, 'General'];
            for (var q = 0; q < keys.length; q++) {
                var key = keys[q];
                if (want[key] === '' ) continue;
                if (String(d.readConfig(key, '')) !== String(want[key])) {
                    d.writeConfig(key, want[key]);
                    changed = true;
                }
            }
            if (changed) d.reloadConfig();
        }
    }
}
JSEOF

# Opt-out: put  MIRROR_WALLPAPER=0  in ~/.config/orizon-multimonitor.conf to keep a different
# wallpaper per monitor.
mirror_enabled() {
    local conf="${XDG_CONFIG_HOME:-$HOME/.config}/orizon-multimonitor.conf"
    [ -f "$conf" ] && grep -qE '^[[:space:]]*MIRROR_WALLPAPER=0' "$conf" && return 1
    return 0
}

sync_wallpaper() {
    mirror_enabled || return 0
    qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$WALLPAPER_JS" >/dev/null 2>&1 || true
}

setup_monitors() {
    qdbus org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$SETUP_JS" >/dev/null 2>&1 || true
}

# A fingerprint of the connected monitors (names + geometry), so that swapping one
# monitor for another is noticed too, not just a change of the count.
# Wayland (default): kscreen-doctor asks KWin itself. X11: xrandr. Last resort: the kernel's DRM state.
# (xrandr under Wayland only shows what XWayland emulates — not reliable for hotplug.)
monitor_signature() {
    local sig=""
    if command -v kscreen-doctor >/dev/null 2>&1; then
        sig="$(kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^Output:|Geometry:' | sort | tr '\n' ';')"
    fi
    if [ -z "$sig" ] && [ "${XDG_SESSION_TYPE:-}" != "wayland" ] && command -v xrandr >/dev/null 2>&1; then
        sig="$(xrandr --listmonitors 2>/dev/null | tail -n +2 | awk '{print $NF, $3}' | sort | tr '\n' ';')"
    fi
    if [ -z "$sig" ]; then
        local st
        for st in /sys/class/drm/card*-*/status; do
            [ -r "$st" ] && [ "$(cat "$st" 2>/dev/null)" = "connected" ] && sig="$sig$(basename "$(dirname "$st")");"
        done
    fi
    printf '%s' "$sig"
}

# --print-js: used by the tests / for debugging
if [ "${1:-}" = "--print-js" ]; then
    printf '%s\n' "$SETUP_JS"
    printf '\n/* ---- wallpaper ---- */\n%s\n' "$WALLPAPER_JS"
    exit 0
fi

# Wait for plasmashell to be ready
for i in $(seq 1 60); do
    qdbus org.kde.plasmashell /PlasmaShell >/dev/null 2>&1 && break
    sleep 2
done
sleep 5

LAST="$(monitor_signature)"
setup_monitors
sync_wallpaper

# Every few seconds: mirror the wallpaper; when the set of monitors changes, also (re)build the panels
while sleep 4; do
    NOW="$(monitor_signature)"
    if [ -n "$NOW" ] && [ "$NOW" != "$LAST" ]; then
        LAST="$NOW"
        sleep 3            # let Plasma create the containment for the new screen
        setup_monitors
        sync_wallpaper
        sleep 7            # second pass: Plasma can assign screens a bit late
        setup_monitors
    fi
    sync_wallpaper
done
