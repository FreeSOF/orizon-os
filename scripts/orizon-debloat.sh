#!/bin/bash
# orizon-debloat — takes the leftovers of a Debian desktop installation out of ORIZON, so that the system is as clean
# as the Ubuntu one was: no Vim / Konqueror / Dragon Player / Akregator / KMail / Kontact / K3b / Reportbug / XTerm ...
#   sudo orizon-debloat            removes them (the installer asks once whether you want that: /etc/orizon/debloat)
#   orizon-debloat --list          shows which of them are installed now
# Safe by design: every removal is SIMULATED first, and a package whose removal would take a part of the desktop with it
# (Plasma, the login screen, Dolphin, LibreOffice, the browser, ...) is NOT removed, only hidden from the menu.
# What the "task-kde-desktop" / "kde-standard" meta packages pulled in stays installed when ORIZON uses it: those
# packages are marked as "installed by hand" first, so that removing the meta package does not orphan them.
[ "$EUID" -ne 0 ] && exec sudo "$0" "$@"
export DEBIAN_FRONTEND=noninteractive PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin"
G='\033[0;32m'; Y='\033[1;33m'; N='\033[0m'
APT=(apt-get -y -o DPkg::Lock::Timeout=900 -o Acquire::Retries=5 -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

# ── what goes ──
JUNK=(
    # KDE applications of the Debian "kde-standard" set that Kubuntu does not have
    akregator konqueror dragonplayer juk k3b kamoso kopete kmail kmail-account-wizard kontact kaddressbook knotes
    kleopatra kmousetool kmouth kmag ktorrent kget krdc krfb konversation sweeper
    # Vim in all its forms (vim-tiny, the small "vi" that Ubuntu also has, stays, with vim-common)
    vim vim-gtk vim-gtk3 vim-athena vim-nox vim-gnome vim-gui-common vim-runtime
    # input methods of other languages (Japanese: "Anthy Dictionary editor" and the like) that task-desktop brings
    anthy anthy-common kasumi ibus-anthy ibus-mozc fcitx-mozc mozc-utils-gui im-config
    # a second document viewer (Okular is the one of ORIZON)
    evince
    # menu entries nobody asked for
    xterm reportbug python3-reportbug debian-reference-common debian-reference-en doc-debian avahi-discover qv4l2
    # Debian branding: wallpapers, boot / login / GRUB themes and logos of Debian (desktop-base), the Debian FAQ
    desktop-base debian-faq sddm-theme-debian-elarun sddm-theme-debian-maui
)
# meta packages: purging them only removes the "list", the applications themselves are handled above and below
METAS=(kde-standard kde-full task-kde-desktop kdepim kdemultimedia kdenetwork kdeutils kdegraphics kdeedu kdeadmin kdetoys kdewebdev kdegames)

# ── what must stay: whatever the desktop is made of. A removal that would touch one of these is cancelled ──
PROTECT=(
    plasma-desktop plasma-workspace kde-plasma-desktop kwin-x11 kwin-wayland kwin-common sddm systemsettings
    dolphin konsole kate gwenview okular ark kde-spectacle spectacle kcalc filelight kinfocenter plasma-discover
    plasma-systemmonitor plasma-nm plasma-pa bluedevil powerdevil kscreen kdeconnect kde-cli-tools kio-extras
    xdg-desktop-portal-kde libreoffice libreoffice-core vlc korganizer flatpak network-manager
    xorg xserver-xorg xserver-xorg-core sudo apt dpkg systemd libc6 bash
    firefox-esr firefox chromium chromium-browser konsole
)
# installed on purpose by ORIZON: marked "installed by hand", so that no cleaning ever takes them away
KEEP=(
    dolphin konsole kate gwenview okular ark kde-spectacle spectacle kcalc filelight kinfocenter plasma-discover
    plasma-discover-backend-flatpak plasma-systemmonitor plasma-nm plasma-pa bluedevil powerdevil print-manager
    kdeconnect kwalletmanager kde-config-gtk-style breeze-gtk-theme ffmpegthumbs kdegraphics-thumbnailers kio-extras
    libreoffice libreoffice-style-breeze vlc korganizer neofetch fastfetch htop btop nano vim-tiny vim-common
    aisleriot gnome-mines kmines kmahjongg kpat klines ksudoku flatpak
    kde-plasma-desktop plasma-desktop plasma-workspace sddm xorg kwin-x11 kwin-wayland
    firefox-esr firefox chromium network-manager cups
)

installed() { dpkg -s "$1" 2>/dev/null | grep -q '^Status: install ok installed'; }
in_list()   { local x="$1"; shift; for y in "$@"; do [ "$x" = "$y" ] && return 0; done; return 1; }
sim_removed() { apt-get -s -o Debug::NoLocking=1 purge "$@" 2>/dev/null | awk '$1 == "Remv" || $1 == "Purg" { sub(/:.*/, "", $2); print $2 }'; }
# prints the protected package that the removal of "$@" would take away (and returns 0), else returns 1
unsafe() { local r; for r in $(sim_removed "$@"); do in_list "$r" "${PROTECT[@]}" && { echo "$r"; return 0; }; done; return 1; }

if [ "${1:-}" = "--list" ]; then
    echo "Debian leftovers that are installed now:"
    for p in "${JUNK[@]}" "${METAS[@]}"; do installed "$p" && echo "  $p"; done
    exit 0
fi
echo -e "${G}[ORIZON]${N} Cleaning the Debian leftovers..."

# 1. what ORIZON uses is "installed by hand": the cleaning below never orphans it
keep_now=(); for p in "${KEEP[@]}"; do installed "$p" && keep_now+=("$p"); done
[ "${#keep_now[@]}" -gt 0 ] && apt-mark manual "${keep_now[@]}" >/dev/null 2>&1

# 2. what the meta packages pulled in (and is not junk) is "installed by hand" too
for m in "${METAS[@]}"; do
    installed "$m" || continue
    for d in $(apt-cache depends --installed "$m" 2>/dev/null | awk '/^ *\|?(Depends|Recommends):/ { print $NF }' | grep -v '^<'); do
        installed "$d" && ! in_list "$d" "${JUNK[@]}" && apt-mark manual "$d" >/dev/null 2>&1
    done
done

# 3. remove: only what is installed, only what is safe
CAND=(); for p in "${JUNK[@]}" "${METAS[@]}"; do installed "$p" && CAND+=("$p"); done
SAFE=(); SKIPPED=()
if [ "${#CAND[@]}" -gt 0 ]; then
    if unsafe "${CAND[@]}" >/dev/null; then
        for p in "${CAND[@]}"; do
            if r=$(unsafe "$p"); then SKIPPED+=("$p (would remove $r)"); else SAFE+=("$p"); fi
        done
    else
        SAFE=("${CAND[@]}")
    fi
fi
if [ "${#SAFE[@]}" -gt 0 ]; then
    echo "  removing: ${SAFE[*]}"
    "${APT[@]}" -qq purge --auto-remove "${SAFE[@]}" >/dev/null 2>&1 || echo -e "  ${Y}⚠ apt could not remove some of them (see: apt-get purge ${SAFE[*]})${N}"
fi
# Debian branding that could not be removed with its package (it is needed by something): its wallpapers go anyway
if installed desktop-base; then
    for d in $(dpkg -L desktop-base 2>/dev/null | grep -E '^/usr/share/wallpapers/[^/]+$'); do rm -rf "$d"; done
fi
# the GRUB menu has to be generated again without the Debian theme
case " ${SAFE[*]} " in *" desktop-base "*) update-grub >/dev/null 2>&1 || true ;; esac
for s in "${SKIPPED[@]}"; do echo -e "  ${Y}kept${N} $s — only hidden from the menu"; done

# 4. they do not come back with the "recommended" packages of something else installed later
mkdir -p /etc/apt/preferences.d
{
    echo "# ORIZON: Debian leftovers that must not be pulled in again as \"recommended\" packages"
    echo "Package: akregator konqueror dragonplayer juk k3b kamoso kopete konversation ktorrent kget krdc krfb \\"
    echo "         vim vim-gtk vim-gtk3 vim-athena vim-nox vim-gnome vim-gui-common reportbug xterm kde-standard kde-full task-kde-desktop"
    echo "Pin: version *"
    echo "Pin-Priority: -1"
} > /etc/apt/preferences.d/orizon-nojunk

# 5. whatever is still there but does not belong to a clean menu: hidden (a copy in /usr/local/share/applications wins
#    over the package's file and survives package updates)
HIDE=(
    vim.desktop gvim.desktop xterm.desktop uxterm.desktop debian-xterm.desktop debian-uxterm.desktop
    htop.desktop btop.desktop avahi-discover.desktop bssh.desktop bvnc.desktop qv4l2.desktop qvidcap.desktop
    im-config.desktop reportbug.desktop
    org.kde.konqueror.desktop org.kde.dragonplayer.desktop org.kde.akregator.desktop org.kde.kmail2.desktop
    org.kde.kontact.desktop org.kde.kaddressbook.desktop org.kde.knotes.desktop org.kde.juk.desktop org.kde.k3b.desktop
    org.kde.kopete.desktop org.kde.kleopatra.desktop org.kde.konversation.desktop
)
mkdir -p /usr/local/share/applications
hidden=0
for id in "${HIDE[@]}"; do
    src="/usr/share/applications/$id"; [ -f "$src" ] || continue
    dst="/usr/local/share/applications/$id"
    cp "$src" "$dst"
    if grep -q '^NoDisplay=' "$dst"; then sed -i 's/^NoDisplay=.*/NoDisplay=true/' "$dst"
    else sed -i '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nNoDisplay=true/' "$dst"; fi
    hidden=$((hidden + 1))
done
update-desktop-database /usr/local/share/applications >/dev/null 2>&1 || true
echo -e "${G}  ✓ Clean${N} (removed: ${#SAFE[@]}, hidden from the menu: $hidden)"
exit 0
