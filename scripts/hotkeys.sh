#!/bin/bash
# ============================================================
#  ORIZON — Windows-style hotkeys for KDE Plasma 5.27 (X11 and Wayland)
#  Run inside the Plasma session (not via sudo). At login it runs by itself ONCE per HOTKEYS_VERSION, so
#  that shortcuts you change later are not put back at every login. To apply them again:  bash hotkeys.sh --force
# ============================================================
HOTKEYS_VERSION=2
MARK="${XDG_CONFIG_HOME:-$HOME/.config}/orizon-hotkeys.version"
if [ "$1" != "--force" ] && [ "$(cat "$MARK" 2>/dev/null)" = "$HOTKEYS_VERSION" ]; then exit 0; fi

GREEN='\033[0;32m'; CYAN='\033[0;36m'; NC='\033[0m'; BOLD='\033[1m'
KW="$(command -v kwriteconfig5 || echo kwriteconfig5)"
echo -e "${CYAN}${BOLD}[ORIZON]${NC} Configuring Windows-style hotkeys..."

# set_hotkey GROUP KEY "current[\tsecond],default,friendly name" "what it does"
# (a second key for the same action is separated by a TAB; "none" = no key)
set_hotkey() {
    "$KW" --file kglobalshortcutsrc --group "$1" --key "$2" "$3"
    echo -e "${GREEN}  ✓${NC} $4"
}
T=$'\t'

# ── Programs: a launcher (a .desktop file made by install-kde.sh) bound to a key ──────────────────────────
set_hotkey "orizon-taskmgr.desktop"       "_launch" "Ctrl+Shift+Esc,none,Task Manager"            "Ctrl+Shift+Esc → Task Manager (System Monitor)"
set_hotkey "orizon-explorer.desktop"      "_launch" "Meta+E,none,File Explorer"                    "Win+E → default file manager"
set_hotkey "org.kde.dolphin.desktop"      "_launch" "none,Meta+E,Dolphin"                          "(Dolphin itself gives Win+E away)"
set_hotkey "orizon-settings.desktop"      "_launch" "Meta+I,none,Settings"                         "Win+I → Settings"
set_hotkey "orizon-about.desktop"         "_launch" "Meta+Pause,none,About this system"            "Win+Pause → About this system"
set_hotkey "orizon-emoji.desktop"         "_launch" "Meta+.${T}Meta+;,none,Emoji"                  "Win+. / Win+; → Emoji"
set_hotkey "orizon-startmenu.desktop"     "_launch" "Ctrl+Esc,none,Start menu"                     "Ctrl+Esc → Start menu"
set_hotkey "orizon-power.desktop"         "_launch" "Meta+X,none,Shut down / log out"              "Win+X → Shut down / log out"
set_hotkey "orizon-desktop-add.desktop"   "_launch" "Meta+Ctrl+D,none,New desktop"                 "Win+Ctrl+D → New virtual desktop"
set_hotkey "orizon-desktop-remove.desktop" "_launch" "Meta+Ctrl+F4,none,Close desktop"             "Win+Ctrl+F4 → Close the virtual desktop"
set_hotkey "org.kde.konsole.desktop"      "_launch" "Ctrl+Alt+T,none,Konsole"                      "Ctrl+Alt+T → Terminal"
set_hotkey "org.kde.ark.desktop"          "_launch" "Meta+Shift+A,none,Ark"                        "Win+Shift+A → Archive manager"

# ── Run / search ──────────────────────────────────────────────────────────────────────────────────────
set_hotkey "org.kde.krunner.desktop" "_launch" "Meta+R${T}Meta+S${T}Meta+Q${T}Alt+F2,Alt+F2,KRunner" "Win+R, Win+S, Win+Q, Alt+F2 → Run / search"

# ── Session ───────────────────────────────────────────────────────────────────────────────────────────
set_hotkey "ksmserver" "Lock Session" "Meta+L${T}Ctrl+Alt+L,Meta+L,Lock Session"   "Win+L → Lock"
set_hotkey "ksmserver" "Log Out"      "Ctrl+Alt+Del,Ctrl+Alt+Del,Log Out"          "Ctrl+Alt+Del → Log out / shut down"

# ── Windows and desktops ──────────────────────────────────────────────────────────────────────────────
set_hotkey "kwin" "Show Desktop"            "Meta+D${T}Meta+M,Meta+D,Show Desktop"                       "Win+D, Win+M → Show desktop"
set_hotkey "kwin" "Overview"                "Meta+Tab${T}Meta+W,Meta+W,Toggle Overview"                  "Win+Tab → Task view (overview of windows)"
set_hotkey "kwin" "Window Close"            "Alt+F4,Alt+F4,Close Window"                                 "Alt+F4 → Close window"
set_hotkey "kwin" "Window Maximize"         "Meta+Up,Meta+PgUp,Maximize Window"                          "Win+↑ → Maximize / restore"
set_hotkey "kwin" "Window Minimize"         "Meta+Down,Meta+PgDown,Minimize Window"                      "Win+↓ → Minimize"
set_hotkey "kwin" "Window Quick Tile Left"  "Meta+Left,Meta+Left,Quick Tile Window to the Left"          "Win+← → Window to the left half"
set_hotkey "kwin" "Window Quick Tile Right" "Meta+Right,Meta+Right,Quick Tile Window to the Right"      "Win+→ → Window to the right half"
set_hotkey "kwin" "Window Quick Tile Top"    "none,Meta+Up,Quick Tile Window to the Top"                 "(Win+↑ is maximize, as in Windows)"
set_hotkey "kwin" "Window Quick Tile Bottom" "none,Meta+Down,Quick Tile Window to the Bottom"            "(Win+↓ is minimize, as in Windows)"
set_hotkey "kwin" "Window to Next Screen"     "Meta+Shift+Right,Meta+Shift+Right,Window to Next Screen"     "Win+Shift+→ → Window to the next monitor"
set_hotkey "kwin" "Window to Previous Screen" "Meta+Shift+Left,Meta+Shift+Left,Window to Previous Screen" "Win+Shift+← → Window to the previous monitor"
set_hotkey "kwin" "Switch to Next Desktop"     "Meta+Ctrl+Right${T}Ctrl+Alt+Right,Ctrl+Alt+Right,Switch to Next Desktop"      "Win+Ctrl+→ → Next virtual desktop"
set_hotkey "kwin" "Switch to Previous Desktop" "Meta+Ctrl+Left${T}Ctrl+Alt+Left,Ctrl+Alt+Left,Switch to Previous Desktop"    "Win+Ctrl+← → Previous virtual desktop"

# ── Clipboard history, screenshots ────────────────────────────────────────────────────────────────────
set_hotkey "klipper" "show-on-mouse-pos" "Meta+V,Ctrl+Alt+V,Show Clipboard Items at Mouse Position" "Win+V → Clipboard history"
set_hotkey "org.kde.spectacle.desktop" "_launch"                     "Print,Print,Spectacle"                     "Print → Screenshot"
set_hotkey "org.kde.spectacle.desktop" "RectangularRegionScreenShot" "Meta+Shift+S,none,Capture Rectangular Region" "Win+Shift+S → Screenshot of a region"
set_hotkey "org.kde.spectacle.desktop" "ActiveWindowScreenShot"      "Alt+Print${T}Meta+Print,none,Capture Active Window" "Alt+Print, Win+Print → Screenshot of the window"

# ── Apply now ─────────────────────────────────────────────────────────────────────────────────────────
echo ""
echo -e "${CYAN}  Applying...${NC}"
QD="$(command -v qdbus || command -v qdbus-qt5)"
[ -n "$QD" ] && "$QD" org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel.reconfigure 2>/dev/null
kquitapp5 kglobalaccel5 2>/dev/null || kquitapp5 kglobalaccel 2>/dev/null
sleep 1
(command -v kglobalaccel5 >/dev/null 2>&1 && kglobalaccel5 >/dev/null 2>&1 &) 2>/dev/null
# the task bar's own Win+1…9 (start / switch to the n-th application) are KDE's defaults and are not touched

mkdir -p "$(dirname "$MARK")" && echo "$HOTKEYS_VERSION" > "$MARK"
echo ""
echo -e "${GREEN}${BOLD}✓ Hotkeys configured!${NC}   (kept at their KDE defaults and already Windows-like: Alt+Tab, Win+←/→, Win+P, Win+1…9, Win+Space)"
echo ""
