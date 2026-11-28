#!/bin/bash
# orizon-install-apps — installs (again) every application that ORIZON preinstalls, and SHOWS why one fails.
#   sudo orizon-install-apps            run it when an application is missing after the installation
#   sudo orizon-install-apps --quiet    only the summary (the installer and the first-boot service use this)
# Debian 12. Packages that are already there are skipped. The reason of a failure is printed, not hidden.
# Exit code: 0 = everything that exists in your repositories is installed, 1 = something could not be installed
# (no network, a locked package database, ...) and it is worth trying again later.
[ "$EUID" -ne 0 ] && exec sudo "$0" "$@"
# This command is "yes, install the set" by itself: run by hand it installs it and remembers that (/etc/orizon/apps).
case "${1:-}" in --quiet|--installer) ;; *) mkdir -p /etc/orizon; echo yes > /etc/orizon/apps ;; esac
export DEBIAN_FRONTEND=noninteractive PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin"
QUIET=0; [ "$1" = "--quiet" ] || [ "$1" = "--installer" ] && QUIET=1
G='\033[0;32m'; R='\033[0;31m'; Y='\033[1;33m'; N='\033[0m'
say() { [ "$QUIET" = 1 ] || echo -e "$@"; }

# apt waits for a lock held by somebody else (PackageKit, apt-daily, Discover) instead of failing at once,
# retries downloads, and never stops to ask about a changed configuration file
APT=(apt-get -y -o DPkg::Lock::Timeout=900 -o Acquire::Retries=5 -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)

# the sources must be usable, or nothing can be installed
sed -i 's/^deb cdrom:/# deb cdrom:/' /etc/apt/sources.list 2>/dev/null || true
say "Updating the package lists..."
"${APT[@]}" -qq update 2>&1 | tail -3 | { [ "$QUIET" = 1 ] && cat >/dev/null || cat; }
# an interrupted earlier installation leaves dpkg half-configured: every later "apt-get install" would fail
dpkg --configure -a >/dev/null 2>&1 || true
"${APT[@]}" -qq -f install >/dev/null 2>&1 || true

# One line per application; "a|b" = the same application under different package names (Debian first, then others):
# the first name that exists in YOUR repositories is installed. The set is the one of Kubuntu (what ORIZON had on Ubuntu).
APPS=(
    # KDE applications, as in Kubuntu
    "dolphin" "gwenview" "ark" "konsole" "kate" "okular" "kde-spectacle|spectacle" "kcalc" "filelight" "kinfocenter"
    "plasma-discover" "plasma-systemmonitor" "plasma-nm" "plasma-pa" "bluedevil"
    "print-manager" "kdeconnect" "kwalletmanager" "kde-config-gtk-style" "breeze-gtk-theme"
    "ffmpegthumbs" "kdegraphics-thumbnailers" "kio-extras"
    # the office, media, calendar
    "libreoffice" "libreoffice-style-breeze" "vlc" "korganizer"
    # tools and fonts
    "neofetch|fastfetch" "htop" "btop" "curl" "wget" "git" "zip" "unzip" "p7zip-full|7zip"
    "fonts-noto" "fonts-jetbrains-mono" "fonts-firacode"
    # Ubuntu-style commands
    "lsb-release" "software-properties-common" "ufw" "bash-completion" "nano" "net-tools" "pciutils" "usbutils"
    # the Flatpak side of the app store
    "flatpak"
)
# (A web browser is NOT in this list: whatever browser you have stays; ORIZON does not install one.)

has_candidate() { local c; c=$(apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ { print $2; exit }'); [ -n "$c" ] && [ "$c" != "(none)" ]; }
is_installed()  { dpkg -s "$1" 2>/dev/null | grep -q '^Status: install ok installed'; }

# install one package, three attempts: a failure caused by a lock, the network or a half-configured dpkg often goes away
install_pkg() {
    local p="$1" n out
    for n in 1 2 3; do
        if out=$("${APT[@]}" -qq install "$p" 2>&1); then return 0; fi
        LAST_ERR=$(printf '%s\n' "$out" | grep -E '^E:|^W:' | head -3)
        dpkg --configure -a >/dev/null 2>&1 || true
        "${APT[@]}" -qq -f install >/dev/null 2>&1 || true
        [ "$n" = 2 ] && "${APT[@]}" -qq update >/dev/null 2>&1
        sleep $((n * 4))
    done
    return 1
}

failed=(); absent=()
for entry in "${APPS[@]}"; do
    IFS='|' read -ra names <<< "$entry"
    shown="${names[0]}"
    done_one=0
    for p in "${names[@]}"; do
        if is_installed "$p"; then say "  ${G}ok${N}        $p"; done_one=1; break; fi
    done
    [ "$done_one" = 1 ] && continue
    chosen=""
    for p in "${names[@]}"; do has_candidate "$p" && { chosen="$p"; break; }; done
    if [ -z "$chosen" ]; then
        # does not exist in these repositories (another Debian release, a component that is off): nothing to retry
        say "  ${Y}not in your repositories${N} ${names[*]}"
        absent+=("$shown"); continue
    fi
    if install_pkg "$chosen"; then
        say "  ${G}installed${N} $chosen"
    else
        echo -e "  ${R}FAILED${N}    $chosen"
        printf '%s\n' "$LAST_ERR" | sed 's/^/              /'
        failed+=("$shown")
    fi
done

# Bazaar (the Flathub store), system-wide
if command -v flatpak >/dev/null 2>&1; then
    timeout 120 flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo >/dev/null 2>&1
    if flatpak info --system io.github.kolunmi.Bazaar >/dev/null 2>&1; then
        say "  ${G}ok${N}        Bazaar (Flatpak)"
    elif out=$(timeout 1200 flatpak install --system -y --noninteractive flathub io.github.kolunmi.Bazaar 2>&1); then
        say "  ${G}installed${N} Bazaar (Flatpak)"
    else
        echo -e "  ${R}FAILED${N}    Bazaar (Flatpak)"
        printf '%s\n' "$out" | tail -3 | sed 's/^/              /'
        failed+=("Bazaar")
    fi
fi

echo
if [ "${#failed[@]}" -eq 0 ]; then
    echo -e "${G}Everything is installed.${N}"
    [ "${#absent[@]}" -gt 0 ] && say "(Not in your repositories, skipped: ${absent[*]})"
    exit 0
fi
echo -e "${Y}Not installed: ${failed[*]}${N}"
echo "The lines marked E: above say why (no network, a locked package database, ...). Run  sudo orizon-install-apps  again later."
exit 1
