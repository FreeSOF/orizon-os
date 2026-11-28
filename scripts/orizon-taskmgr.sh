#!/bin/sh
# Task Manager (Ctrl+Shift+Esc): KDE System Monitor on its "Processes" page.
# (--page-id / --page-name: whichever the installed version understands; an unknown page just opens the default one)
if command -v plasma-systemmonitor >/dev/null 2>&1; then
    exec plasma-systemmonitor --page-id processes --page-name Processes "$@"
elif command -v ksysguard >/dev/null 2>&1; then
    exec ksysguard "$@"
elif command -v konsole >/dev/null 2>&1; then
    for top in btop htop top; do
        command -v "$top" >/dev/null 2>&1 && exec konsole -e "$top"
    done
fi
echo "No task manager found: sudo apt install plasma-systemmonitor" >&2
exit 1
