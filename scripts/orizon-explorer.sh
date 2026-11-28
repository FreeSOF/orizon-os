#!/bin/bash
# ============================================================
#  orizon-explorer — Win+E: open the DEFAULT file manager
#
#  Opens the folder given as argument (default: the home folder) with
#  whatever application is registered for folders in the system
#  (System Settings → Default Applications → File Manager), not a
#  hard-wired Dolphin. Change the default there and Win+E follows.
# ============================================================
target="${1:-$HOME}"

# orizon-open tries KIO (the default application for folders, inode/directory), xdg-open and others in turn
if command -v orizon-open >/dev/null 2>&1; then
    exec orizon-open "$target"
fi
# xdg-open under KDE asks KIO for the default application for folders (inode/directory)
if command -v xdg-open >/dev/null 2>&1; then
    exec xdg-open "$target"
fi

# no xdg-utils: take the first file manager that is installed
for fm in dolphin nautilus thunar pcmanfm nemo; do
    if command -v "$fm" >/dev/null 2>&1; then
        exec "$fm" "$target"
    fi
done
echo "orizon-explorer: no file manager found" >&2
exit 1
