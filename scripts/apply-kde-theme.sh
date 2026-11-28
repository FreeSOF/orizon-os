#!/bin/bash
# Kept under its old name (the installer, `orizon --theme` and older scripts call it): the themes are applied by
# orizon-theme.sh, which was written from scratch and never restarts the Plasma shell.
exec "$(dirname "$(readlink -f "$0")")/orizon-theme.sh" "$@"
