# Orizon-OS
**A streamlined Debian-based environment designed for simplicity.**

Orizon-OS is a custom desktop experience built on top of Debian 12 "bookworm" with KDE Plasma 5.27. The desktop runs on **Wayland** by default; the X11 session stays installed and can be chosen on the login screen. It is designed to make the transition from Windows to Linux as seamless as possible for average users.


## 🚀 Quick Installation

To transform a fresh Debian 12 installation (a normal install, with or without a desktop) into Orizon-OS, open a terminal and run it as root (`su -`, or `sudo` if you have it):

```bash
# Clone the repository
git clone https://github.com/FreeSOF/orizon-os.git

# Enter the directory
cd orizon-os

# Make the script executable and run it (as root; on a fresh Debian: "su -" first, then cd to this folder)
chmod +x install-kde.sh
sudo ./install-kde.sh
```

Options (environment variables):

| Variable | Meaning |
|---|---|
| `ORIZON_SESSION=x11` | make the X11 session the default instead of Wayland (e.g. in a virtual machine without 3D) |
| `ORIZON_USER=name` | the desktop user (otherwise: `$SUDO_USER`, the logged-in user, or the first normal account) |
| `ORIZON_FORCE=1` | run on a system that is not Debian 12 (not supported) |

Notes for Debian 12: the login screen (SDDM 0.19) itself runs on X11 — that is normal, the desktop after the login is Wayland. The Ubuntu font is in Debian's `non-free` component; when it is not available, Noto Sans is used.
## 📝 Some screenshots?
![Orizon1](https://i.postimg.cc/Gm7r97dY/67.png)
![Orizon2](https://i.postimg.cc/Qd4sV4hp/gazan.png)
![Orizon3](https://i.postimg.cc/Jz6mt6MN/sixseven.png)

*PUBLIC BETA. THIS PROJECT MAY BE UNSTABLE. ALL IS SUBJECT TO CHANGE.*


end of readme )

## Themes

The ORIZON global themes **Orizon Light**, **Orizon Dark** and **Orizon Twilight** are built from the KDE **Breeze**, **Breeze Dark** and **Breeze Twilight** themes (copies; the stock ones stay as they are) (`scripts/orizon-breeze-themes.sh`):
ORIZON icons (ePapirus), the ORIZON wallpaper, splash screen, lock screen and the default taskbar — Start (Win 10, 28 px) · Search (Win 11, 28 px) · apps · separator · weather · app tray · language · system tray · date and time · notifications · Show desktop.
`orizon --theme dark|light|twilight` or System Settings → Global Theme. An update (`update-kde.sh`) never changes the theme, icons, wallpaper or panel of existing users: the look is set only by a fresh installation and for new users.
Win+S opens the ORIZON search; Win opens Start.

## Hotkeys (Windows-style)

Set at the first login (and again with `bash /opt/orizon/scripts/hotkeys.sh --force`); change them any time in System Settings → Shortcuts.

| Keys | Action |
|---|---|
| Ctrl+Shift+Esc | Task Manager (System Monitor) |
| Win+E | File manager (the default one) |
| Win+D / Win+M | Show desktop |
| Win+L | Lock the screen |
| Win+R / Win+S / Win+Q | Run / search (KRunner) |
| Win+I | Settings |
| Win+Pause | About this system |
| Win+Tab | Task view (overview of all windows) |
| Win+↑ / Win+↓ | Maximize or restore / minimize the window |
| Win+← / Win+→ | Window to the left / right half of the screen |
| Win+Shift+←/→ | Window to the other monitor |
| Win+Ctrl+D / Win+Ctrl+F4 | New / close virtual desktop |
| Win+Ctrl+←/→ | Previous / next virtual desktop |
| Win+V | Clipboard history |
| Win+. or Win+; | Emoji |
| Win+X | Shut down / log out |
| Ctrl+Esc | Start menu |
| Print, Win+Shift+S, Alt+Print | Screenshot: screen, a region, the window |
| Alt+F4 / Alt+Tab | Close the window / switch windows |
| Win+Space or Alt+Shift | Switch the keyboard layout |
| Win+1 … 9, Win+P | Task bar applications, display mode (KDE defaults) |
| Ctrl+Alt+Del | Log out / shut down |
| Ctrl+Alt+T | Terminal |
