#!/bin/bash
# ORIZON - preview the Plymouth "remove installation media" screen.
# Run as root from a text console (Ctrl+Alt+F3), NOT from inside the desktop.
#   orizon-plymouth-test.sh            # shutdown-style screen with eject icon
#   orizon-plymouth-test.sh boot       # same text on the normal boot screen
[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 1; }
MODE="${1:-shutdown}"
MSG="Please remove the installation media, then press ENTER"
plymouth-set-default-theme orizon 2>/dev/null || true
plymouthd --mode="$MODE" --tty="$(tty)" --debug --debug-file=/tmp/plymouth-orizon.log
plymouth show-splash
sleep 3
plymouth ask-question --prompt="$MSG" >/dev/null
plymouth quit
