#!/bin/bash
# ═══════════════════════════════════════════════════════════════════════════
#  orizon-cursors — the only cursor themes of ORIZON are Breeze (all its variants) and Adwaita. Every other cursor theme that
#  a package brings (Oxygen, whiteglass/redglass/handhelds of xcursor-themes, DMZ, Bibata ...) is removed from the list in
#  System Settings → Cursors. Run by the installer and by apt after every dpkg run (a package may bring them back).
#  The packages themselves are not purged (a purge could take a meta package with it): only their cursor files go.
# ═══════════════════════════════════════════════════════════════════════════
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
HOOK=0; [ "${1:-}" = "--hook" ] && HOOK=1
KEPT='^(breeze|Breeze|Adwaita|default)'

for base in /usr/share/icons /usr/local/share/icons; do
    [ -d "$base" ] || continue
    for d in "$base"/*/; do
        d="${d%/}"; name="$(basename "$d")"
        [ -d "$d/cursors" ] || continue
        echo "$name" | grep -Eq "$KEPT" && continue
        rm -rf "$d/cursors"
        # a theme that was only a cursor theme (no icon folders left): the whole folder goes
        if ! find "$d" -mindepth 1 -maxdepth 1 -type d | grep -q .; then rm -rf "$d"; fi
        [ "$HOOK" = 1 ] || echo "  - cursor theme $name removed"
    done
done
[ "$HOOK" = 1 ] && exit 0

# users: a removed cursor theme in use -> Breeze
kept_theme() { case "$1" in breeze*|Breeze*|Adwaita*|"") return 0 ;; *) return 1 ;; esac; }
for h in /home/*/ /etc/skel; do
    h="${h%/}"; f="$h/.config/kcminputrc"
    [ -f "$f" ] || continue
    cur="$(awk -F= '/^cursorTheme=/{print $2; exit}' "$f")"
    kept_theme "$cur" || { sed -i 's/^cursorTheme=.*/cursorTheme=breeze_cursors/' "$f"; echo "  - $h: cursor theme $cur -> breeze_cursors"; }
    for g in "$h/.config/gtk-3.0/settings.ini" "$h/.config/gtk-4.0/settings.ini"; do
        [ -f "$g" ] || continue
        c="$(awk -F= '/^gtk-cursor-theme-name=/{print $2; exit}' "$g")"
        kept_theme "$c" || sed -i 's/^gtk-cursor-theme-name=.*/gtk-cursor-theme-name=breeze_cursors/' "$g"
    done
done
exit 0
