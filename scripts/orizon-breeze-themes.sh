#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════
#  orizon-breeze-themes — builds the ORIZON global themes (Orizon Light, Orizon Dark, Orizon Twilight) from the stock KDE
#  Breeze themes: each is a COPY of org.kde.breeze / breezedark / breezetwilight with ORIZON's things put on top. The stock
#  Breeze themes stay as they are. No Kvantum themes or own colour schemes: the colours, the widget style, the Plasma style
#  and the window decoration are Breeze's own.
#
#  What is changed in each copy (com.orizon.orizon-light / -dark / -twilight in /usr/share/plasma/look-and-feel):
#    - defaults:  ORIZON icons (ORIZON-Light / ORIZON-Dark = ePapirus + ORIZON's action icons and Start logo),
#                 the ORIZON wallpaper, the ORIZON splash screen, this package as the lock-screen theme
#    - layouts:   the ORIZON taskbar: Start (Win 10) · Search (Win 11) · apps · separator · weather · app tray ·
#                 language · system tray · date and time · notifications · Show desktop
#    - lockscreen, fonts: the ORIZON lock screen (the same look as the login screen)
#    - previews:  the ORIZON wallpaper as the thumbnail of the theme in System Settings
#  The script is safe to run again (it is run by the installer, the updater and after every upgrade of the Plasma packages,
#  which may put stock files back). It also moves existing users off the old Kvantum / own colour scheme settings.
#
#    orizon-breeze-themes            patch the three packages + migrate users (needs root)
# ═══════════════════════════════════════════════════════════════════════════
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
HOOK=0; [ "${1:-}" = "--hook" ] && HOOK=1        # run by apt after every dpkg run: quick, and only if the stock files came back

SELF="$(readlink -f "$0")"
BASE="$(dirname "$(dirname "$SELF")")"                    # /opt/orizon  or  the install folder
OVERLAY=""
for d in "$BASE/kde/breeze-overlay" /opt/orizon/kde/breeze-overlay; do [ -d "$d/layouts" ] && { OVERLAY="$d"; break; }; done
[ -n "$OVERLAY" ] || { echo "orizon-breeze-themes: kde/breeze-overlay not found" >&2; exit 1; }

LAF_DIR=/usr/share/plasma/look-and-feel
WALLPAPER=/usr/share/backgrounds/orizon/orizon-default.png

restore_stock() {   # <stock id>: an earlier ORIZON version patched the stock Breeze package itself — put its defaults back
    local pkg="$LAF_DIR/$1"
    if [ -f "$pkg/contents/defaults.breeze-orig" ]; then
        cp -f "$pkg/contents/defaults.breeze-orig" "$pkg/contents/defaults" && rm -f "$pkg/contents/defaults.breeze-orig"
    fi
    cmp -s "$pkg/contents/layouts/org.kde.plasma.desktop-layout.js" "$OVERLAY/layouts/org.kde.plasma.desktop-layout.js" 2>/dev/null \
        && rm -f "$pkg/contents/layouts/org.kde.plasma.desktop-layout.js"
}

patch_package() {   # <stock id> <new id> <new name> <icon theme> <fallback icon theme>
    local stock="$1" id="$2" name="$3" icons="$4" fallback="$5" pkg="$LAF_DIR/$2" src="$LAF_DIR/$1"
    if [ ! -d "$src/contents" ]; then echo "  ! $stock is not installed (plasma-workspace): skipped"; return 0; fi
    [ -d "/usr/share/icons/$icons" ] || icons="$fallback"
    restore_stock "$stock"
    if [ "$HOOK" = 1 ] && [ -f "$pkg/contents/defaults" ]; then return 0; fi       # nothing was lost: the copy is ours
    rm -rf "$pkg"; cp -r "$src" "$pkg"
    cp -f "$src/contents/defaults" "$pkg/contents/defaults.breeze-orig" 2>/dev/null
    # the name and the id of the copy (a Plasma 5.27 package has metadata.desktop, a newer one metadata.json)
    if [ -f "$pkg/metadata.desktop" ]; then
        sed -i -e '/^Name\[/d' -e '/^Comment\[/d' -e '/^Keywords\[/d' \
               -e "s/^Name=.*/Name=$name/" -e "s/^X-KDE-PluginInfo-Name=.*/X-KDE-PluginInfo-Name=$id/" \
               -e 's/^Comment=.*/Comment=ORIZON Linux, based on KDE Breeze/' "$pkg/metadata.desktop"
    fi
    if [ -f "$pkg/metadata.desktop" ]; then
        grep -q '^X-Plasma-APIVersion=' "$pkg/metadata.desktop" \
            && sed -i 's/^X-Plasma-APIVersion=.*/X-Plasma-APIVersion=2/' "$pkg/metadata.desktop" \
            || printf '\nX-Plasma-APIVersion=2\n' >> "$pkg/metadata.desktop"
    fi
    if [ -f "$pkg/metadata.json" ]; then
        python3 - "$pkg/metadata.json" "$id" "$name" << 'PYJ'
import json, sys
f, pid, name = sys.argv[1:4]
d = json.load(open(f, encoding="utf-8"))
d.setdefault("KPlugin", {})["Id"] = pid
d["KPlugin"]["Name"] = name
d["X-Plasma-APIVersion"] = "2"          # the lock screen of a package below version 2 is refused by the greeter
d["KPlugin"] = {k: v for k, v in d["KPlugin"].items() if not k.startswith("Name[")}
json.dump(d, open(f, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PYJ
    fi
    # the splash screen is ONE for all three themes (com.orizon.splash, "Orizon"): a copy of Breeze's own would show up in
    # System Settings → Splash Screen as a second "Orizon Light" / "Orizon Dark"
    rm -rf "$pkg/contents/splash"
    mkdir -p "$pkg/contents/layouts" "$pkg/contents/lockscreen" "$pkg/contents/fonts" "$pkg/contents/previews"
    cp -f "$OVERLAY/previews/"* "$pkg/contents/previews/" 2>/dev/null    # the thumbnails in System Settings: the ORIZON wallpaper
    cp -f "$OVERLAY/layouts/"* "$pkg/contents/layouts/"
    cp -rf "$OVERLAY/lockscreen/." "$pkg/contents/lockscreen/"
    cp -rf "$OVERLAY/fonts/." "$pkg/contents/fonts/"

    # the defaults file is rebuilt from the stock one every time, so nothing piles up
    local wstyle=Breeze
    find /usr/lib /usr/lib64 -name liborizonstyle.so -path '*styles*' 2>/dev/null | grep -q . && wstyle=orizon
    python3 - "$pkg/contents/defaults.breeze-orig" "$pkg/contents/defaults" "$icons" "$WALLPAPER" "$id" "$wstyle" << 'PYEOF'
import sys
src, dst, icons, wallpaper, pid, wstyle = sys.argv[1:7]
try:
    lines = open(src, encoding="utf-8").read().splitlines()
except OSError:
    lines = []
sections, order, cur = {}, [], None
for ln in lines:
    s = ln.strip()
    if s.startswith("[") and s.endswith("]"):
        cur = s
        if cur not in sections:
            sections[cur] = []
            order.append(cur)
    elif cur is not None and s:
        sections[cur].append(s)
def put(sec, key, val):
    if sec not in sections:
        sections[sec] = []; order.append(sec)
    kept = [l for l in sections[sec] if l.split("=", 1)[0].strip() != key]
    kept.append(key + "=" + val)
    sections[sec] = kept
put("[kdeglobals][KDE]", "widgetStyle", wstyle)                           # Breeze, with the ORIZON menus on top
put("[kdeglobals][Icons]", "Theme", icons)                                   # ORIZON icons (ePapirus)
# the wallpaper of the desktop: every wallpaper section that is not the lock screen's
wp = [s for s in order if "Wallpaper" in s and not s.startswith("[kscreenlockerrc]")]
if not wp:
    wp = ["[Wallpaper][org.kde.image][General]"]
for s in wp:
    put(s, "Image", wallpaper)
put("[ksplashrc][KSplash]", "Engine", "KSplashQML")                          # the ORIZON splash screen
put("[ksplashrc][KSplash]", "Theme", "com.orizon.splash")
put("[kscreenlockerrc][Greeter]", "Theme", pid)                              # the lock screen of this package
put("[kwinrc][org.kde.kdecoration2]", "library", "org.kde.breeze")           # Breeze window decoration, ORIZON buttons
put("[kwinrc][org.kde.kdecoration2]", "theme", "Breeze")
put("[kwinrc][org.kde.kdecoration2]", "ButtonsOnLeft", "MF")
put("[kwinrc][org.kde.kdecoration2]", "ButtonsOnRight", "IAX")
with open(dst, "w", encoding="utf-8") as f:
    for s in order:
        f.write(s + "\n" + "\n".join(sections[s]) + "\n\n")
PYEOF
    chmod -R a+rX "$pkg"
    echo "  ✓ $name ($id)  (icons: $icons)"
}

echo "ORIZON themes = Breeze + the ORIZON taskbar, icons, wallpaper, splash and lock screen"
patch_package org.kde.breeze.desktop         com.orizon.orizon-light    "Orizon Light"    ORIZON-Light ePapirus
patch_package org.kde.breezedark.desktop     com.orizon.orizon-dark     "Orizon Dark"     ORIZON-Dark  ePapirus-Dark
patch_package org.kde.breezetwilight.desktop com.orizon.orizon-twilight "Orizon Twilight" ORIZON-Light ePapirus
for st in org.kde.breeze.desktop org.kde.breezedark.desktop org.kde.breezetwilight.desktop; do restore_stock "$st"; done

# The lock screen: also in the stock Breeze packages, whatever the lock screen theme is, ORIZON's is shown. (The greeter uses
# the package named in kscreenlockerrc, else the global theme, and falls back to org.kde.breeze.desktop when it refuses one.)
for st in org.kde.breeze.desktop org.kde.breezedark.desktop org.kde.breezetwilight.desktop; do
    sp="$LAF_DIR/$st/contents"
    [ -d "$sp" ] || continue
    if ! cmp -s "$OVERLAY/lockscreen/LockScreenUi.qml" "$sp/lockscreen/LockScreenUi.qml" 2>/dev/null; then
        mkdir -p "$sp/lockscreen" "$sp/fonts"
        cp -rf "$OVERLAY/lockscreen/." "$sp/lockscreen/"; cp -rf "$OVERLAY/fonts/." "$sp/fonts/"
        chmod -R a+rX "$sp"
        echo "  ✓ the ORIZON lock screen is in $st as well"
    fi
done

# the "Add Panel" button of the edit mode toolbar (also after an upgrade of plasma-desktop, which brings the stock file back)
[ -f "$(dirname "$SELF")/orizon-edit-toolbar.sh" ] && bash "$(dirname "$SELF")/orizon-edit-toolbar.sh" 2>&1 | tail -1
[ "$HOOK" = 1 ] && exit 0

# what the old Orizon themes left behind
rm -rf /usr/share/Kvantum/Orizon /usr/share/Kvantum/Orizon-Light /usr/share/themes/Orizon-Dark
rm -f /usr/share/color-schemes/Orizon-Dark.colors /usr/share/color-schemes/Orizon-Light.colors
# the ORIZON menu style (rounded context menus) now sits on top of Breeze; without its plug-in the widget style is plain Breeze

# ── existing users: the removed packages -> the Breeze ones ──
migrate_home() {
    local h="$1" f
    [ -d "$h/.config" ] || return 0
    f="$h/.config/kdeglobals"
    if [ -f "$f" ]; then
        sed -i -e 's/^ColorScheme=Orizon-Dark$/ColorScheme=BreezeDark/' \
               -e 's/^ColorScheme=Orizon-Light$/ColorScheme=BreezeLight/' \
               -e 's/^widgetStyle=\(kvantum\|kvantum-dark\)$/widgetStyle=Breeze/' "$f"
        # "orizon" without its plug-in would fall back to Kvantum's default look
        find /usr/lib /usr/lib64 -name liborizonstyle.so -path '*styles*' 2>/dev/null | grep -q . || sed -i 's/^widgetStyle=orizon$/widgetStyle=Breeze/' "$f"
    fi
    # an earlier version of this script patched the stock Breeze themes and set them: move to the ORIZON copies (once)
    if [ ! -f /var/lib/orizon/breeze-laf-migrated ]; then
        for f in "$h/.config/kdeglobals" "$h/.config/kscreenlockerrc"; do
            [ -f "$f" ] && sed -i -e 's/^\(LookAndFeelPackage\|Theme\)=org\.kde\.breeze\.desktop$/\1=com.orizon.orizon-light/' \
                                  -e 's/^\(LookAndFeelPackage\|Theme\)=org\.kde\.breezedark\.desktop$/\1=com.orizon.orizon-dark/' \
                                  -e 's/^\(LookAndFeelPackage\|Theme\)=org\.kde\.breezetwilight\.desktop$/\1=com.orizon.orizon-twilight/' "$f"
        done
    fi
    rm -f "$h/.config/orizon-theme-state"
    rm -rf "$h/.config/Kvantum" "$h/.local/share/color-schemes/Orizon-Dark.colors" "$h/.local/share/color-schemes/Orizon-Light.colors"
    chown -R --reference="$h" "$h/.config" 2>/dev/null || true
}
for h in /home/*/ /etc/skel; do migrate_home "${h%/}"; done
mkdir -p /var/lib/orizon && touch /var/lib/orizon/breeze-laf-migrated

command -v kbuildsycoca5 >/dev/null 2>&1 && kbuildsycoca5 --noincremental >/dev/null 2>&1
exit 0
