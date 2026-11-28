#!/bin/bash
# ============================================================
#  orizon-original-names — show the ORIGINAL application names in the
#  menu (no translations)
#
#  For every launcher in the game category it makes a copy in
#  /usr/local/share/applications (which takes precedence over
#  /usr/share/applications) without the localized Name[xx], GenericName[xx],
#  Comment[xx] and Keywords[xx] lines. The menu then falls back to the
#  untranslated Name= / Comment= of the package.
#
#      sudo orizon-original-names                 games only (default)
#      sudo ORIZON_ORIGINAL_NAMES=all orizon-original-names   every application
#      sudo orizon-original-names --restore       remove all overrides
#
#  Runs automatically after every apt/dpkg operation, so new or updated
#  packages stay consistent.
# ============================================================
set -u

DEST="${ORIZON_OVERRIDE_DIR:-/usr/local/share/applications}"
SRC_DIRS="${ORIZON_APPS_DIRS:-/usr/share/applications /var/lib/snapd/desktop/applications /var/lib/flatpak/exports/share/applications}"
SCOPE="${ORIZON_ORIGINAL_NAMES:-games}"
MARK="# X-ORIZON-OriginalNames"

[ -d "$DEST" ] || mkdir -p "$DEST" 2>/dev/null || exit 0

if [ "${1:-}" = "--restore" ]; then
    grep -lx "$MARK" "$DEST"/*.desktop 2>/dev/null | xargs -r rm -f
    echo "Overrides removed."
    exit 0
fi

declare -A seen=()
count=0

for dir in $SRC_DIRS; do
    [ -d "$dir" ] || continue
    for f in "$dir"/*.desktop; do
        [ -f "$f" ] || continue
        base="$(basename "$f")"
        [ -z "${seen[$base]:-}" ] || continue

        # scope: games only, unless asked for everything
        if [ "$SCOPE" != "all" ] && ! grep -qE '^Categories=(.*;)?Game(;|$)' "$f"; then
            continue
        fi
        # nothing translated -> nothing to do
        grep -qE '^(Name|GenericName|Comment|Keywords)\[[^]]*\]=' "$f" || continue

        seen[$base]=1
        tmp="$DEST/.$base.tmp"
        if sed -E '/^(Name|GenericName|Comment|Keywords)\[[^]]*\]=/d' "$f" > "$tmp"; then
            printf '\n%s\n' "$MARK" >> "$tmp"
            chmod 644 "$tmp"
            mv -f "$tmp" "$DEST/$base"
            count=$((count + 1))
        else
            rm -f "$tmp"
        fi
    done
done

# drop overrides whose source package is gone (or is no longer in scope)
for o in "$DEST"/*.desktop; do
    [ -f "$o" ] || continue
    grep -qx "$MARK" "$o" 2>/dev/null || continue            # not ours
    [ -n "${seen[$(basename "$o")]:-}" ] || rm -f "$o"
done

if [ "$count" -gt 0 ]; then
    command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DEST" 2>/dev/null
fi
echo "Original names: $count launcher(s) updated."
exit 0
