#!/usr/bin/env bash
# =====================================================================
#  Noctalia v5 desktop installer for Linux
#  https://github.com/Abijspy/noctalia-installer
#
#  Sets up Noctalia on any compositor it supports: niri, Hyprland,
#  Sway, Scroll, Mango, Labwc, Umbriel and KDE Plasma, on every
#  distribution Noctalia packages for: Arch, Fedora, openSUSE,
#  Debian/Ubuntu, Void, Alpine Edge, Chimera, Gentoo and Solus
#  (configs only on NixOS, Guix and others). Full-screen installer in
#  Noctalia's colors; works from a bare TTY, even as root. On Arch it
#  can install yay or paru.
#
#  Usage:
#    ./install.sh                     # TUI installer (default)
#    ./install.sh --no-tui            # plain text prompts
#    ./install.sh --yes               # no prompts, accept defaults
#
#  Options (also preset the TUI choices):
#    --compositors=niri,hyprland      # niri hyprland sway scroll mango labwc umbriel kde
#    --aur-helper=auto|paru|yay|none  # auto: keep an installed one, else paru if needed
#    --user=NAME                      # user to set up (when run as root)
#    --terminal=alacritty|kitty|foot|ghostty|wezterm
#    --file-manager=luciole|nautilus|dolphin|thunar|nemo|caja|pcmanfm|pcmanfm-qt|
#                   cosmic-files|krusader|doublecmd|yazi|ranger|lf|nnn|mc|none
#    --browser=firefox|librewolf|brave|mullvad|tor|ungoogled|zen|chromium|none
#    --layout=us                      # keyboard layout(s), e.g. us,de
#    --no-apps                        # skip file manager and browser
#    --no-greeter                     # skip Noctalia Greeter + greetd
#    --lid-fix                        # lock before suspend on lid close
#    --stock-bar                      # keep Noctalia's default bar (no bar preset)
#    --wallpaper=moonrise|aurora|dunes|waves|nebula|orbit|none
#                                     # bundled wallpaper to use (none: Noctalia's own)
#    --theme=rose-pine|catppuccin|tokyo-night|gruvbox|nord|dracula|kanagawa|ayu|eldritch|noctalia|wallpaper
#                                     # colour theme for Noctalia, window borders, apps and terminal
#    --no-app-theme                   # leave GTK/Qt apps, icons and cursor alone
#    --no-fonts                       # don't install Inter and JetBrains Mono Nerd Font
#    --no-user-dirs                   # don't create Documents, Downloads, Music, …
#    --flathub                        # install Flatpak and add Flathub
#    --no-avatar                      # don't use Noctalia's owl as your profile picture
#    --no-see-through                 # keep the terminal and file manager opaque (no blur behind them)
#    --dt-wallpapers                  # also download Derek Taylor's wallpaper collection (large)
#    --scale=auto|1|1.25|1.5|1.75|2|none
#                                     # display scale (auto: per display, from its size); none: don't touch displays
#    --variant=intl                   # keyboard layout variant(s), comma separated like --layout
#    --switch-key=alt-shift|ctrl-shift|caps|ralt|menu
#                                     # key that switches between layouts (with two or more)
#    --caps=normal|escape|ctrl|swap   # what Caps Lock does
#    --no-services                    # don't enable NetworkManager, Bluetooth, power profiles
#    --no-nvidia-fix                  # don't apply the NVIDIA tweaks (modeset, niri VRAM)
#    --dry-run                        # show what would be installed and written; change nothing
#    --uninstall                      # undo what this installer did (restores your backups)
#    --version                        # print the installer version
#
#  Straight from GitHub (a tagged release, so the script and its
#  configs always match):
#    curl -fsSL https://raw.githubusercontent.com/Abijspy/noctalia-installer/v1.2.3/install.sh | bash
# =====================================================================
set -euo pipefail

VERSION="1.2.3"
# Configs come from the same release as this script. Override with
# NOCTALIA_INSTALLER_REF=main to test unreleased changes.
REPO_REF="${NOCTALIA_INSTALLER_REF:-v$VERSION}"
REPO_RAW="https://raw.githubusercontent.com/Abijspy/noctalia-installer/$REPO_REF"
GREETD_CONF="/etc/greetd/config.toml"
LOG="/tmp/noctalia-niri-install.log"

# ---------- defaults ----------
ASSUME_YES=0
NO_TUI=0
INSTALL_APPS=1
INSTALL_GREETER=1
LID_FIX=0
TYPE_TO_LAUNCH=1
POLKIT_AGENT=1
BAR_PRESET=1
WALLPAPER="moonrise"
SWITCH_DM=1
TARGET_USER=""
NEW_USER_PASS=""
CREATE_USER=0
TERM_APP="alacritty"
FM_APP="auto"   # Luciole where the AUR is available, else Nautilus
BROWSER_APP="firefox"
KB_LAYOUT="us"
COMPOSITORS="niri"
COMPS_FROM_FLAG=0
AUR_HELPER="auto"
SERVICES=1
NVIDIA_FIX=1
COLOR_THEME="rose-pine"
DARK_APPS=1
FONTS=1
USER_DIRS=1
FLATHUB=0
AVATAR=1
SEE_THROUGH=1   # terminal and file manager slightly see-through, so the blur behind them shows
DT_WALLS=0
SCALE="auto"
KB_VARIANT=""
KB_SWITCH="alt-shift"
KB_CAPS="normal"
DRY_RUN=0
UNINSTALL=0

usage() { awk 'NR > 2 && /^# =====/ { exit } NR > 2' "${BASH_SOURCE[0]:-$0}" 2>/dev/null | sed 's/^# \{0,1\}//'; }

for arg in "$@"; do
    case "$arg" in
        -y|--yes)          ASSUME_YES=1 ;;
        --no-tui)          NO_TUI=1 ;;
        --no-apps)         INSTALL_APPS=0 ;;
        --no-greeter)      INSTALL_GREETER=0 ;;
        --lid-fix)         LID_FIX=1 ;;
        --stock-bar)       BAR_PRESET=0 ;;
        --wallpaper=*)     WALLPAPER="${arg#*=}" ;;
        --user=*)          TARGET_USER="${arg#*=}" ;;
        --terminal=*)      TERM_APP="${arg#*=}" ;;
        --file-manager=*)  FM_APP="${arg#*=}" ;;
        --browser=*)       BROWSER_APP="${arg#*=}" ;;
        --layout=*)        KB_LAYOUT="${arg#*=}" ;;
        --compositors=*)   COMPOSITORS="${arg#*=}"; COMPS_FROM_FLAG=1 ;;
        --aur-helper=*)    AUR_HELPER="${arg#*=}" ;;
        --theme=*)         COLOR_THEME="${arg#*=}" ;;
        --no-app-theme)    DARK_APPS=0 ;;
        --no-fonts)        FONTS=0 ;;
        --no-user-dirs)    USER_DIRS=0 ;;
        --flathub)         FLATHUB=1 ;;
        --no-avatar)       AVATAR=0 ;;
        --no-see-through)  SEE_THROUGH=0 ;;
        --dt-wallpapers)   DT_WALLS=1 ;;
        --scale=*)         SCALE="${arg#*=}" ;;
        --variant=*)       KB_VARIANT="${arg#*=}" ;;
        --switch-key=*)    KB_SWITCH="${arg#*=}" ;;
        --caps=*)          KB_CAPS="${arg#*=}" ;;
        --no-services)     SERVICES=0 ;;
        --no-nvidia-fix)   NVIDIA_FIX=0 ;;
        --dry-run)         DRY_RUN=1 ;;
        --uninstall)       UNINSTALL=1 ;;
        --version)         echo "noctalia-installer $VERSION"; exit 0 ;;
        -h|--help)         usage; exit 0 ;;
        *) echo "Unknown option: $arg (see --help)"; exit 1 ;;
    esac
done

check_opt() {  # check_opt name value allowed...
    local name="$1" val="$2"; shift 2
    local a; for a in "$@"; do [[ $val == "$a" ]] && return 0; done
    echo "Invalid --$name=$val (allowed: $*)"; exit 1
}
check_opt terminal     "$TERM_APP"    alacritty kitty foot ghostty wezterm
check_opt file-manager "$FM_APP"      auto luciole nautilus dolphin thunar nemo caja pcmanfm pcmanfm-qt cosmic-files krusader doublecmd yazi ranger lf nnn mc none
check_opt browser      "$BROWSER_APP" firefox librewolf brave mullvad tor ungoogled zen chromium none
[[ $KB_LAYOUT =~ ^[a-z]{2,}(,[a-z]{2,})*$ ]] || { echo "Invalid --layout=$KB_LAYOUT (e.g. us or us,de)"; exit 1; }
check_opt aur-helper   "$AUR_HELPER"  auto paru yay none
check_opt wallpaper    "$WALLPAPER"   moonrise aurora dunes waves nebula orbit none
check_opt theme        "$COLOR_THEME" rose-pine catppuccin tokyo-night gruvbox nord dracula kanagawa ayu eldritch noctalia wallpaper
check_opt scale        "$SCALE"       auto 1 1.25 1.5 1.75 2 none
check_opt switch-key   "$KB_SWITCH"   alt-shift ctrl-shift caps ralt menu
check_opt caps         "$KB_CAPS"     normal escape ctrl swap
[[ $KB_VARIANT =~ ^[a-z0-9_]*(,[a-z0-9_]*)*$ ]] || { echo "Invalid --variant=$KB_VARIANT (e.g. intl or intl,)"; exit 1; }

# Colour themes: id | Noctalia's palette name | menu label | description
THEME_TABLE=(
    "rose-pine|Rosé Pine|Rose Pine|soft purple and rose · matches the configs"
    "catppuccin|Catppuccin|Catppuccin|pastel mauve on dark blue-grey"
    "tokyo-night|Tokyo-Night|Tokyo Night|deep blue with violet accents"
    "gruvbox|Gruvbox|Gruvbox|warm retro browns and oranges"
    "nord|Nord|Nord|cool arctic blues"
    "dracula|Dracula|Dracula|purple and pink"
    "kanagawa|Kanagawa|Kanagawa|ink-wash blues and autumn colours"
    "ayu|Ayu|Ayu|dark with warm orange accents"
    "eldritch|Eldritch|Eldritch|neon teal and green"
    "noctalia|Noctalia|Noctalia|Noctalia's own palette"
    "wallpaper||From your wallpaper|generated from the wallpaper, updates with it"
)
theme_field() { local r; for r in "${THEME_TABLE[@]}"; do [[ ${r%%|*} == "$1" ]] && { cut -d'|' -f"$2" <<< "$r"; return; }; done; }
WALLPAPERS_ON=1; [[ $WALLPAPER == none ]] && { WALLPAPERS_ON=0; WALLPAPER=moonrise; }

# Bundled wallpapers (configs/wallpapers/noctalia-<id>.jpg): id | description
WALLPAPER_TABLE=(
    "moonrise|crescent moon over deep navy"
    "aurora|mint and lavender aurora"
    "dunes|layered hills under a low moon"
    "waves|flowing lavender lines"
    "nebula|soft colour clouds"
    "orbit|minimal concentric rings"
)

# ---------- compositors Noctalia supports ----------
# id | name | repo packages | AUR packages | start command | description (no commas)
COMP_TABLE=(
    "niri|niri|niri xwayland-satellite xdg-desktop-portal-gnome||niri-session|scrollable tiling · blur · overview"
    "hyprland|Hyprland|hyprland xdg-desktop-portal-hyprland xorg-xwayland||start-hyprland|dynamic tiling · Lua config"
    "sway|Sway|sway xdg-desktop-portal-wlr xorg-xwayland||sway|i3-style tiling"
    "scroll|Scroll|xdg-desktop-portal-wlr xorg-xwayland|sway-scroll|scroll|Sway with a scrolling layout"
    "mango|Mango|mangowm xdg-desktop-portal-wlr xorg-xwayland||mango|dwl-based tiling with tags"
    "labwc|Labwc|labwc xdg-desktop-portal-wlr xorg-xwayland||labwc|stacking · Openbox-like"
    "umbriel|Umbriel|umbriel xdg-desktop-portal-umbriel||umbriel|Noctalia's own compositor"
    "kde|KDE Plasma|plasma-desktop xdg-desktop-portal-kde||startplasma-wayland|full desktop · fewer Noctalia features"
)
comp_field() {  # comp_field ID FIELD_NUMBER
    local row
    for row in "${COMP_TABLE[@]}"; do
        [[ ${row%%|*} == "$1" ]] && { cut -d'|' -f"$2" <<< "$row"; return 0; }
    done
    return 1
}
COMPS=()
IFS=, read -ra COMPS <<< "$COMPOSITORS"
(( ${#COMPS[@]} > 0 )) || { echo "--compositors needs at least one compositor"; exit 1; }
for c in "${COMPS[@]}"; do
    comp_field "$c" 1 >/dev/null || { echo "Unknown compositor '$c' (use: niri hyprland sway scroll mango labwc umbriel kde)"; exit 1; }
done

has_comp()      { local c; for c in "${COMPS[@]}"; do [[ $c == "$1" ]] && return 0; done; return 1; }
needs_aur()     { local c; for c in "${COMPS[@]}"; do [[ -n $(comp_aur_pkgs "$c") ]] && return 0; done; return 1; }
aur_comp_names() { local c n=(); for c in "${COMPS[@]}"; do [[ -n $(comp_aur_pkgs "$c") ]] && n+=("$(comp_field "$c" 2)"); done; local IFS=/; echo "${n[*]}"; }
comp_names()    { local c n=(); for c in "${COMPS[@]}"; do n+=("$(comp_field "$c" 2)"); done; local IFS=,; echo "${n[*]}" | sed 's/,/, /g'; }
# Lid lock is wired up only in configs that can bind the lid switch.
lid_supported() { local c; for c in "${COMPS[@]}"; do case $c in niri|sway|scroll) ;; *) return 1 ;; esac; done; return 0; }

# ---------- browsers ----------
# id | name | description | Arch repo pkg | Arch AUR pkg | native pkg elsewhere | binaries to look for | Flathub id
BROWSER_TABLE=(
    "firefox|Firefox|Mozilla|firefox||firefox|firefox firefox-bin|org.mozilla.firefox"
    "librewolf|LibreWolf|Firefox fork with privacy defaults||librewolf-bin|librewolf|librewolf|io.gitlab.librewolf-community"
    "brave|Brave|Chromium with ad and tracker blocking||brave-bin|brave-browser|brave brave-browser|com.brave.Browser"
    "mullvad|Mullvad Browser|anti-fingerprinting, no Tor||mullvad-browser-bin|mullvad-browser|mullvad-browser|net.mullvad.MullvadBrowser"
    "tor|Tor Browser|browses over the Tor network|torbrowser-launcher||torbrowser-launcher|torbrowser-launcher|org.torproject.torbrowser-launcher"
    "ungoogled|Ungoogled Chromium|Chromium without Google services||ungoogled-chromium-bin|ungoogled-chromium|ungoogled-chromium chromium|io.github.ungoogled_software.ungoogled_chromium"
    "zen|Zen Browser|Firefox-based · vertical tabs||zen-browser-bin|zen-browser|zen-browser zen|app.zen_browser.zen"
    "chromium|Chromium|open-source Chrome|chromium||chromium|chromium chromium-browser|org.chromium.Chromium"
)
browser_field() {  # browser_field ID FIELD_NUMBER
    local row
    for row in "${BROWSER_TABLE[@]}"; do
        [[ ${row%%|*} == "$1" ]] && { cut -d'|' -f"$2" <<< "$row"; return 0; }
    done
    return 1
}
# ---------- file managers ----------
# id | name | description | kind (gui/tui) | package names to try | Gentoo atom | command
FM_TABLE=(
    "luciole|Luciole|Noctalia's own · native Wayland|gui|luciole luciole-nightly||luciole"
    "nautilus|Nautilus|GNOME Files|gui|nautilus|gnome-base/nautilus|nautilus"
    "dolphin|Dolphin|KDE · tabs and split view|gui|dolphin|kde-apps/dolphin|dolphin"
    "thunar|Thunar|Xfce · lightweight|gui|thunar Thunar|xfce-base/thunar|thunar"
    "nemo|Nemo|Cinnamon · dual pane|gui|nemo|gnome-extra/nemo|nemo"
    "caja|Caja|MATE · classic|gui|caja|mate-base/caja|caja"
    "pcmanfm|PCManFM|LXDE · very light GTK|gui|pcmanfm pcmanfm-gtk3|x11-misc/pcmanfm|pcmanfm"
    "pcmanfm-qt|PCManFM-Qt|LXQt · very light Qt|gui|pcmanfm-qt|lxqt-base/pcmanfm-qt|pcmanfm-qt"
    "cosmic-files|COSMIC Files|COSMIC · written in Rust|gui|cosmic-files|cosmic-base/cosmic-files|cosmic-files"
    "krusader|Krusader|twin panel · for power users|gui|krusader|kde-misc/krusader|krusader"
    "doublecmd|Double Commander|twin panel · Total Commander-like|gui|doublecmd-qt6 doublecmd-qt doublecmd-gtk doublecmd-gtk2 doublecmd|app-misc/doublecmd|doublecmd"
    "yazi|Yazi|terminal · fast · image previews|tui|yazi|app-misc/yazi|yazi"
    "ranger|ranger|terminal · vim keys|tui|ranger|app-misc/ranger|ranger"
    "lf|lf|terminal · minimal|tui|lf|app-misc/lf|lf"
    "nnn|nnn|terminal · tiny and fast|tui|nnn|app-misc/nnn|nnn"
    "mc|Midnight Commander|terminal · twin panel|tui|mc|app-misc/mc|mc"
)
fm_field() {  # fm_field ID FIELD_NUMBER
    local row
    for row in "${FM_TABLE[@]}"; do
        [[ ${row%%|*} == "$1" ]] && { cut -d'|' -f"$2" <<< "$row"; return 0; }
    done
    return 1
}
# How each terminal runs a program: terminal file managers open inside it.
term_exec() {  # term_exec TERMINAL -> launch prefix
    case $1 in
        alacritty) echo "alacritty -e" ;; ghostty) echo "ghostty -e" ;;
        wezterm)   echo "wezterm start --" ;; *) echo "$1" ;;   # kitty, foot take the command directly
    esac
}
fm_command() {  # what Mod+E runs
    local c; c="$(fm_field "$FM_APP" 7)"
    if [[ $(fm_field "$FM_APP" 4) == tui ]]; then echo "$(term_exec "$TERM_APP") $c"; else echo "$c"; fi
}
declare -A FM_PKG   # id -> package that's available here ("" = none)
fm_scan() {  # look up every file manager's package once
    [[ ${FM_SCANNED:-0} -eq 1 ]] && return 0
    FM_SCANNED=1
    local row id cands c
    for row in "${FM_TABLE[@]}"; do
        id=${row%%|*}
        if [[ $FAMILY == gentoo ]]; then cands="$(fm_field "$id" 6)"; else cands="$(fm_field "$id" 5)"; fi
        FM_PKG[$id]=""
        if [[ $CONFIGS_ONLY -eq 1 ]]; then FM_PKG[$id]=${cands%% *}; continue; fi
        for c in $cands; do pkg_ok "$c" && { FM_PKG[$id]=$c; break; }; done
    done
    true   # a missing last candidate must not end the script under set -e
}
# Luciole, Noctalia's file manager, is the default wherever its stable
# package exists (Arch extra, and Noctalia's repositories for Debian/Ubuntu,
# openSUSE and Void). Fedora only has nightly builds (Terra): offered, not
# picked by default.
fm_resolve() {  # turn FM_APP=auto into Luciole or Nautilus
    [[ $FM_APP == auto ]] || return 0
    fm_scan
    if [[ ${FM_PKG[luciole]} == luciole ]]; then FM_APP=luciole; else FM_APP=nautilus; fi
}
# Wayland app IDs of the GUI file managers, for the see-through window rule.
# Luciole and the terminals set their own background opacity instead (text stays crisp).
fm_app_id() {
    case $FM_APP in
        nautilus) echo "^(org.gnome.Nautilus)$" ;;     dolphin) echo "^(org.kde.dolphin)$" ;;
        thunar) echo "^(thunar|Thunar)$" ;;            nemo) echo "^(nemo|Nemo)$" ;;
        caja) echo "^(caja|Caja)$" ;;                  pcmanfm) echo "^(pcmanfm)$" ;;
        pcmanfm-qt) echo "^(pcmanfm-qt)$" ;;           cosmic-files) echo "^(com.system76.CosmicFiles)$" ;;
        krusader) echo "^(org.kde.krusader)$" ;;       doublecmd) echo "^(doublecmd|DoubleCmd)$" ;;
    esac
}
# Blur shows only where a compositor blurs behind windows (KDE: when the app asks).
blur_comp() { has_comp niri || has_comp hyprland || has_comp mango || has_comp umbriel || has_comp kde; }
luciole_wanted() { [[ $INSTALL_APPS -eq 1 && $FM_APP == luciole ]]; }

FLATPAK_BIN=/var/lib/flatpak/exports/bin
BROWSER_CMD=""   # what Mod+B runs; set once the browser is installed

EXISTING_HELPER=""
for h in paru yay; do command -v "$h" >/dev/null && { EXISTING_HELPER=$h; break; }; done
default_helper() {
    [[ $FAMILY == arch ]] || { echo none; return; }
    if [[ -n $EXISTING_HELPER ]]; then echo "$EXISTING_HELPER"
    elif needs_aur; then echo paru
    else echo none; fi
}

# =====================================================================
#  Distribution support
#  Noctalia packages: https://docs.noctalia.dev/noctalia/getting-started/installation/
# =====================================================================
# For testing: NOCTALIA_OS_RELEASE=/path/to/os-release overrides detection.
OS_RELEASE_FILE="${NOCTALIA_OS_RELEASE:-/etc/os-release}"
osval() {  # osval KEY — read a value from os-release without sourcing it
    [[ -r $OS_RELEASE_FILE ]] || return 0
    sed -n "s/^$1=//p" "$OS_RELEASE_FILE" | head -n1 | sed 's/^["'\'']//; s/["'\'']$//'
}
OS_ID="$(osval ID)"; OS_LIKE="$(osval ID_LIKE)"; OS_NAME="$(osval PRETTY_NAME)"
[[ -z $OS_NAME ]] && OS_NAME="$(osval NAME)"; [[ -z $OS_NAME ]] && OS_NAME="Linux"
OS_VERSION_ID="$(osval VERSION_ID)"; OS_CODENAME="$(osval VERSION_CODENAME)"; OS_UBUNTU_CODENAME="$(osval UBUNTU_CODENAME)"

# FAMILY: arch fedora opensuse debian void alpine chimera gentoo solus,
# or "configs" (NixOS, Guix, anything else): write configs only.
FAMILY=configs; FAMILY_NOTE=""
case " $OS_ID $OS_LIKE " in
    *" nixos "*)                FAMILY_NOTE="NixOS is configured declaratively: add noctalia and your compositor to your Nix config." ;;
    *" guix "*)                 FAMILY_NOTE="Guix: install the noctalia-shell package (gnu packages window-management) or the noctalia channel." ;;
    *" arch "*|*" archlinux "*) FAMILY=arch ;;
    *" chimera "*)              FAMILY=chimera ;;
    *" alpine "*)               FAMILY=alpine ;;
    *" void "*)                 FAMILY=void ;;
    *" gentoo "*)               FAMILY=gentoo ;;
    *" solus "*)                FAMILY=solus ;;
    *" rhel "*|*" centos "*)    FAMILY_NOTE="$OS_NAME has no Noctalia packages; install Noctalia manually (see its docs)." ;;
    *" fedora "*)               FAMILY=fedora ;;
    *" suse "*|*" opensuse "*|*opensuse-*) FAMILY=opensuse ;;
    *" debian "*|*" ubuntu "*)  FAMILY=debian ;;
    *)                          FAMILY_NOTE="$OS_NAME isn't one of the distributions Noctalia packages for." ;;
esac

# Release checks for the Noctalia repositories.
DEB_SUITE=""
if [[ $FAMILY == debian ]]; then
    case "${OS_UBUNTU_CODENAME:-$OS_CODENAME}" in
        trixie)        DEB_SUITE=trixie ;;
        sid|forky)     DEB_SUITE=unstable ;;
        resolute)      DEB_SUITE=resolute ;;
        stonking)      DEB_SUITE=stonking ;;
        *) FAMILY=configs
           FAMILY_NOTE="Noctalia's APT repository covers Debian 13 (trixie), Debian sid, and Ubuntu 26.04 / 26.10; this is ${OS_CODENAME:-an unknown release}." ;;
    esac
    [[ $(dpkg --print-architecture 2>/dev/null) =~ ^(amd64|arm64)$ ]] || { [[ $FAMILY == debian ]] && FAMILY=configs && FAMILY_NOTE="Noctalia's APT repository has amd64 and arm64 packages only."; }
fi
if [[ $FAMILY == fedora && ${OS_VERSION_ID%%.*} =~ ^[0-9]+$ && ${OS_VERSION_ID%%.*} -lt 44 ]]; then
    FAMILY=configs; FAMILY_NOTE="Noctalia is in Fedora's repositories from Fedora 44."
fi
SUSE_FLAVOR=""
if [[ $FAMILY == opensuse ]]; then
    case $OS_ID in
        opensuse-tumbleweed) SUSE_FLAVOR=Tumbleweed ;;
        opensuse-slowroll)   SUSE_FLAVOR=Slowroll ;;
        opensuse-leap)       SUSE_FLAVOR=Leap ;;
        *)                   SUSE_FLAVOR=Tumbleweed ;;
    esac
    if [[ $SUSE_FLAVOR == Leap && ${OS_VERSION_ID%%.*} -lt 16 ]]; then FAMILY=configs; FAMILY_NOTE="Noctalia needs openSUSE Tumbleweed, Slowroll or Leap 16."; fi
fi
if [[ $FAMILY == alpine && $OS_VERSION_ID != *_alpha* ]]; then
    FAMILY=configs; FAMILY_NOTE="Noctalia's Alpine packages are for Alpine Edge."
fi

case $FAMILY in
    arch) FAMILY_LABEL="Arch Linux" ;; fedora) FAMILY_LABEL="Fedora" ;; opensuse) FAMILY_LABEL="openSUSE $SUSE_FLAVOR" ;;
    debian) FAMILY_LABEL="$OS_NAME" ;; void) FAMILY_LABEL="Void Linux" ;; alpine) FAMILY_LABEL="Alpine Edge" ;;
    chimera) FAMILY_LABEL="Chimera Linux" ;; gentoo) FAMILY_LABEL="Gentoo" ;; solus) FAMILY_LABEL="Solus" ;;
    *) FAMILY_LABEL="$OS_NAME" ;;
esac
CONFIGS_ONLY=0; [[ $FAMILY == configs ]] && CONFIGS_ONLY=1
HAS_SYSTEMD=0; [[ -d /run/systemd/system ]] && HAS_SYSTEMD=1
# Only Arch has the AUR; the greeter is packaged for these systemd distros.
GREETER_DISTRO=0; case $FAMILY in arch|fedora|opensuse|debian) GREETER_DISTRO=1 ;; esac
[[ $FAMILY == opensuse && $SUSE_FLAVOR == Leap ]] && GREETER_DISTRO=0
[[ $HAS_SYSTEMD -eq 1 ]] || GREETER_DISTRO=0

# ---------- package names per distribution ----------
# pkgs GENERIC -> this distribution's package name(s); empty = not packaged.
pkgs() {
    local g=$1
    if [[ $FAMILY == gentoo ]]; then
        case $g in
            noctalia) echo gui-apps/noctalia ;;          polkit) echo sys-auth/polkit ;;
            keyring) echo gnome-base/gnome-keyring ;;    portal-gtk) echo sys-apps/xdg-desktop-portal-gtk ;;
            audio) echo "media-video/pipewire media-video/wireplumber" ;;
            media) echo "media-sound/playerctl app-misc/brightnessctl" ;;
            fonts) echo "media-fonts/noto media-fonts/noto-emoji" ;;
            sudo) echo app-admin/sudo ;;                 curl) echo net-misc/curl ;;
            alacritty) echo x11-terms/alacritty ;;       kitty) echo x11-terms/kitty ;;
            foot) echo gui-apps/foot ;;                  ghostty) echo x11-terms/ghostty ;;
            wezterm) echo x11-terms/wezterm ;;           nautilus) echo gnome-base/nautilus ;;
            thunar) echo xfce-base/thunar ;;             dolphin) echo kde-apps/dolphin ;;
            nemo) echo gnome-extra/nemo ;;               firefox) echo www-client/firefox-bin ;;
            chromium) echo www-client/chromium ;;
            gtk-theme) echo x11-themes/adw-gtk3 ;;       icons) echo x11-themes/papirus-icon-theme ;;
            qtct) echo x11-misc/qt6ct ;;                 cursor) echo x11-themes/adwaita-icon-theme ;;
            dconf) echo gnome-base/dconf ;;              ui-font) echo media-fonts/inter ;;
            user-dirs) echo x11-misc/xdg-user-dirs ;;    flatpak) echo sys-apps/flatpak ;;
            xz) echo app-arch/xz-utils ;;                wlr-randr) echo gui-apps/wlr-randr ;;
            accounts) echo sys-apps/accountsservice ;;
            *) echo "" ;;
        esac
        return
    fi
    case "$FAMILY:$g" in
        *:noctalia)        echo noctalia ;;
        *:greeter)         [[ $GREETER_DISTRO -eq 1 ]] && echo noctalia-greeter ;;
        debian:polkit)     echo polkitd ;;
        *:polkit)          echo polkit ;;
        *:keyring)         echo gnome-keyring ;;
        *:portal-gtk)      echo xdg-desktop-portal-gtk ;;
        fedora:audio|opensuse:audio) echo "pipewire wireplumber pipewire-pulseaudio" ;;
        void:audio|chimera:audio|solus:audio) echo "pipewire wireplumber" ;;
        *:audio)           echo "pipewire wireplumber pipewire-pulse" ;;
        *:media)           echo "playerctl brightnessctl" ;;
        arch:fonts)        echo "noto-fonts noto-fonts-emoji ttf-jetbrains-mono-nerd" ;;
        fedora:fonts)      echo "google-noto-sans-fonts google-noto-color-emoji-fonts jetbrains-mono-fonts" ;;
        opensuse:fonts)    echo "google-noto-sans-fonts noto-coloremoji-fonts jetbrains-mono-fonts" ;;
        debian:fonts)      echo "fonts-noto-core fonts-noto-color-emoji fonts-jetbrains-mono" ;;
        void:fonts)        echo "noto-fonts-ttf noto-fonts-emoji" ;;
        alpine:fonts|chimera:fonts) echo "font-noto font-noto-emoji" ;;
        solus:fonts)       echo "noto-sans-ttf noto-emoji" ;;
        *:sudo)            echo sudo ;;
        *:curl)            echo curl ;;
        arch:networkmanager) echo networkmanager ;;
        debian:networkmanager) echo network-manager ;;
        *:networkmanager)  echo NetworkManager ;;
        arch:bluetooth)    echo "bluez bluez-utils" ;;
        *:bluetooth)       echo bluez ;;
        *:power)           echo power-profiles-daemon ;;
        arch:gtk-theme)    echo adw-gtk-theme ;;
        fedora:gtk-theme)  echo adw-gtk3-theme ;;
        *:gtk-theme)       echo adw-gtk3 ;;
        *:icons)           echo papirus-icon-theme ;;
        *:qtct)            echo qt6ct ;;
        arch:cursor)       echo adwaita-cursors ;;
        fedora:cursor)     echo adwaita-cursor-theme ;;
        *:cursor)          echo adwaita-icon-theme ;;
        debian:dconf)      echo "dconf-gsettings-backend libglib2.0-bin" ;;
        *:dconf)           echo dconf ;;
        arch:ui-font)      echo inter-font ;;
        fedora:ui-font)    echo rsms-inter-fonts ;;
        opensuse:ui-font)  echo inter-fonts ;;
        debian:ui-font)    echo fonts-inter ;;
        *:ui-font)         echo font-inter ;;
        arch:nerd-font)    echo ttf-jetbrains-mono-nerd ;;
        *:nerd-font)       echo "" ;;   # downloaded from the Nerd Fonts release instead
        *:user-dirs)       echo xdg-user-dirs ;;
        *:flatpak)         echo flatpak ;;
        debian:xz)         echo xz-utils ;;
        *:xz)              echo xz ;;
        *:wlr-randr)       echo wlr-randr ;;
        *:accounts)        echo accountsservice ;;
        *)                 echo "$g" ;;   # apps share their names across distributions
    esac
}

# Compositor packages: main package first, then portals / Xwayland.
comp_repo_pkgs() {
    local id=$1
    if [[ $FAMILY == arch ]]; then comp_field "$id" 3; return; fi
    case "$FAMILY:$id" in
        fedora:niri|opensuse:niri)   echo "niri xwayland-satellite xdg-desktop-portal-gnome" ;;
        *:niri)
            case $FAMILY in gentoo) echo gui-wm/niri ;; *) echo "niri xdg-desktop-portal-gnome" ;; esac ;;
        void:hyprland)               echo "" ;;
        gentoo:hyprland)             echo "gui-wm/hyprland gui-libs/xdg-desktop-portal-hyprland" ;;
        *:hyprland)                  echo "hyprland xdg-desktop-portal-hyprland" ;;
        gentoo:sway)                 echo "gui-wm/sway gui-libs/xdg-desktop-portal-wlr" ;;
        *:sway)                      echo "sway xdg-desktop-portal-wlr" ;;
        gentoo:labwc)                echo "gui-wm/labwc gui-libs/xdg-desktop-portal-wlr" ;;
        *:labwc)                     echo "labwc xdg-desktop-portal-wlr" ;;
        debian:umbriel)              echo "umbriel xdg-desktop-portal-umbriel" ;;
        fedora:umbriel)              echo "umbriel-nightly" ;;
        opensuse:umbriel)            [[ $SUSE_FLAVOR != Leap ]] && echo "umbriel-git" ;;
        fedora:kde)                  echo "plasma-desktop xdg-desktop-portal-kde" ;;
        opensuse:kde)                echo "plasma6-workspace xdg-desktop-portal-kde" ;;
        debian:kde)                  echo "plasma-desktop xdg-desktop-portal-kde" ;;
        void:kde)                    echo "kde-plasma xdg-desktop-portal-kde" ;;
        alpine:kde|chimera:kde|solus:kde) echo "plasma-desktop" ;;
        gentoo:kde)                  echo "kde-plasma/plasma-meta" ;;
        *)                           echo "" ;;   # scroll, mango: not packaged outside Arch
    esac
}
# The command that starts a compositor from a TTY. Umbriel 1.0 ships
# start-umbriel, which runs it as a proper systemd/dinit session.
comp_cmd() {
    if [[ $1 == umbriel ]] && command -v start-umbriel >/dev/null; then echo start-umbriel; else comp_field "$1" 5; fi
}
comp_aur_pkgs() { [[ $FAMILY == arch ]] && comp_field "$1" 4; true; }

# Packages that come from a repository the installer adds, so they can't
# be looked up before the install starts.
from_added_repo() {
    case "$FAMILY:$1" in
        debian:noctalia|debian:noctalia-greeter|debian:umbriel|debian:xdg-desktop-portal-umbriel|debian:luciole) return 0 ;;
        fedora:noctalia-greeter|fedora:umbriel-nightly|fedora:luciole-nightly|opensuse:umbriel-git|opensuse:luciole) return 0 ;;
        void:noctalia|void:luciole|alpine:noctalia|chimera:noctalia|gentoo:gui-apps/noctalia) return 0 ;;
    esac
    return 1
}

# Where a browser will come from here: repo, aur or flatpak.
browser_source() {  # browser_source ID
    local id=$1 native aur
    [[ $id == none ]] && { echo none; return; }
    if [[ $FAMILY == arch ]]; then
        native="$(browser_field "$id" 4)"; aur="$(browser_field "$id" 5)"
        if [[ -n $native ]] && pm_has "$native"; then echo repo; return; fi
        if [[ -n $aur && $AUR_HELPER != none && $AUR_HELPER != auto ]]; then echo aur; return; fi
        if [[ -n $aur && $AUR_HELPER == auto && -n $EXISTING_HELPER ]]; then echo aur; return; fi
        echo flatpak; return
    fi
    native="$(browser_field "$id" 6)"
    [[ $FAMILY == gentoo ]] && native="$(pkgs "$id")"   # Gentoo atoms: only Firefox and Chromium
    if [[ -n $native ]] && pm_has "$native"; then echo repo; return; fi
    echo flatpak
}

# ---------- package manager ----------
pm_has() {  # pm_has PKG — is it in the configured repositories?
    local p=$1
    case $FAMILY in
        arch)     pacman -Si "$p" &>/dev/null ;;
        fedora)   [[ -n $(dnf -q repoquery --available "$p" 2>/dev/null) ]] ;;
        opensuse) zypper -n -q search -x -t package "$p" &>/dev/null ;;
        debian)   apt-cache show "$p" &>/dev/null ;;
        void)     xbps-query -R "$p" &>/dev/null ;;
        alpine|chimera) [[ -n $(apk search -x "$p" 2>/dev/null) ]] ;;
        gentoo)   compgen -G "/var/db/repos/*/$p/*.ebuild" >/dev/null ;;
        solus)    eopkg info "$p" &>/dev/null ;;
        *)        return 1 ;;
    esac
}
pkg_ok() { from_added_repo "$1" || pm_has "$1"; }

pm_install() {  # pm_install PKG...
    case $FAMILY in
        arch)
            # A -git build you already have (e.g. umbriel-git from before Umbriel
            # reached [extra]) stays: swapping it would need a conflict prompt.
            local p keep=()
            for p; do
                if pacman -Qq "$p-git" &>/dev/null; then echo "==> Keeping $p-git (installed) instead of $p"; else keep+=("$p"); fi
            done
            [[ ${#keep[@]} -gt 0 ]] || return 0
            as_root pacman -Syu --needed --noconfirm "${keep[@]}" ;;
        fedora)   as_root dnf install -y "$@" ;;
        opensuse) as_root zypper -n --gpg-auto-import-keys install --auto-agree-with-licenses "$@" ;;
        debian)   as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@" ;;
        void)     as_root xbps-install -Sy "$@" ;;
        alpine|chimera) as_root apk add "$@" ;;
        gentoo)   as_root emerge --noreplace --ask=n "$@" ;;
        solus)    as_root eopkg install -y "$@" ;;
    esac
}

pm_refresh() {
    case $FAMILY in
        opensuse) as_root zypper -n --gpg-auto-import-keys refresh ;;
        debian)   as_root apt-get update ;;
        # "yes" accepts the new repository key; run it in sh so its SIGPIPE
        # exit (once xbps is done) isn't seen by our pipefail.
        void)     as_root sh -c 'yes | xbps-install -S' ;;
        alpine|chimera) as_root apk update ;;
        solus)    as_root eopkg update-repo ;;
        *)        true ;;
    esac
}

download() {  # download URL DEST
    if command -v curl >/dev/null; then curl -fsSL "$1" -o "$2"
    elif command -v wget >/dev/null; then wget -qO "$2" "$1"
    else die "Need curl or wget to download $1"; fi
}

# Add the Noctalia (and related) repositories, as Noctalia's docs describe.
setup_repos() {
    local t="$TMP_DIR/repo"; mkdir -p "$t"
    case $FAMILY in
        debian)
            command -v curl >/dev/null || pm_install curl ca-certificates
            download https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb "$t/keyring.deb"
            as_root dpkg -i "$t/keyring.deb"
            download "https://pkg.noctalia.dev/deb/noctalia-$DEB_SUITE.sources" "$t/noctalia.sources"
            as_root install -m 644 "$t/noctalia.sources" "/etc/apt/sources.list.d/noctalia-$DEB_SUITE.sources"
            if [[ $DEB_SUITE == trixie ]] && ! grep -rqs 'trixie-backports' /etc/apt/sources.list /etc/apt/sources.list.d/; then
                printf 'Types: deb\nURIs: http://deb.debian.org/debian\nSuites: trixie-backports\nComponents: main\nSigned-By: /usr/share/keyrings/debian-archive-keyring.gpg\n' \
                    | as_root tee /etc/apt/sources.list.d/debian-trixie-backports.sources >/dev/null
            fi
            ok "Added Noctalia's APT repository ($DEB_SUITE)" ;;
        fedora)
            if [[ $INSTALL_GREETER -eq 1 ]] || has_comp umbriel || luciole_wanted; then
                # Terra carries noctalia-greeter, Umbriel and Luciole (nightly) for Fedora.
                as_root dnf install -y --nogpgcheck --repofrompath 'terra,https://repos.fyralabs.com/terra$releasever' terra-release
                ok "Added the Terra repository"
            fi ;;
        opensuse)
            if has_comp umbriel || luciole_wanted; then
                as_root zypper -n addrepo --refresh --name 'Noctalia Project' \
                    "https://download.opensuse.org/repositories/home:neifua:Noctalia/openSUSE_${SUSE_FLAVOR}/home:neifua:Noctalia.repo" || true
                ok "Added the Noctalia OBS repository"
            fi ;;
        void)
            echo 'repository=https://universalrepo.pages.dev/void' | as_root tee /etc/xbps.d/10-universalrepository.conf >/dev/null
            ok "Added the UniversalRepository for Void" ;;
        alpine)
            download https://downloads.sourceforge.net/project/universalrepository/alpine/universalrepository.rsa.pub "$t/universalrepository.rsa.pub"
            as_root install -m 644 "$t/universalrepository.rsa.pub" /etc/apk/keys/
            grep -qs 'universalrepository/alpine/community' /etc/apk/repositories \
                || echo 'https://downloads.sourceforge.net/project/universalrepository/alpine/community' | as_root tee -a /etc/apk/repositories >/dev/null
            ok "Added the UniversalRepository for Alpine" ;;
        chimera)
            as_root apk add chimera-repo-user
            ok "Enabled Chimera's user repository" ;;
        gentoo)
            as_root emerge --noreplace --ask=n app-eselect/eselect-repository
            as_root eselect repository enable guru || true
            as_root emaint sync -r guru
            as_root mkdir -p /etc/portage/package.accept_keywords
            echo "gui-apps/noctalia ~$(portageq envvar ARCH 2>/dev/null || echo amd64)" \
                | as_root tee /etc/portage/package.accept_keywords/noctalia >/dev/null
            ok "Enabled the GURU overlay for Noctalia" ;;
    esac
    pm_refresh
}

# ---------- plain output helpers ----------
c_blue=$'\e[1;34m'; c_green=$'\e[1;32m'; c_yellow=$'\e[1;33m'; c_red=$'\e[1;31m'; c_off=$'\e[0m'
WARN_FILE="$(mktemp)"
TMP_DIR="$(mktemp -d)"
STATE="$TMP_DIR/state"
UI=plain
INSTALL_STARTED=0

info() { printf '%s==>%s %s\n' "$c_blue" "$c_off" "$*"; }
ok()   { printf '%s ✓ %s %s\n' "$c_green" "$c_off" "$*"; }
warn() { printf '%s !  %s %s\n' "$c_yellow" "$c_off" "$*"; echo "$*" >> "$WARN_FILE"; }
die()  { printf '%s ✗  %s %s\n' "$c_red" "$c_off" "$*" >&2; exit 1; }

SUDOERS_TMP="/etc/sudoers.d/99-noctalia-installer-tmp"
cleanup() {
    [[ $UI == tui ]] && ui_restore
    # The temporary no-password sudo rule never outlives the installer
    if [[ $EUID -eq 0 ]]; then rm -f "$SUDOERS_TMP"
    elif command -v sudo >/dev/null; then sudo -n rm -f "$SUDOERS_TMP" 2>/dev/null; fi
    rm -rf "$TMP_DIR" "$WARN_FILE"
    [[ -n ${KEEPALIVE_PID:-} ]] && kill "$KEEPALIVE_PID" 2>/dev/null
    true
}
trap cleanup EXIT

# ---------- environment checks ----------
if [[ $CONFIGS_ONLY -eq 0 ]]; then
    case $FAMILY in
        arch) PM=pacman ;; fedora) PM=dnf ;; opensuse) PM=zypper ;; debian) PM=apt-get ;;
        void) PM=xbps-install ;; alpine|chimera) PM=apk ;; gentoo) PM=emerge ;; solus) PM=eopkg ;;
    esac
    command -v "$PM" >/dev/null || die "$FAMILY_LABEL detected, but $PM is missing."
fi
[[ $AUR_HELPER != auto && $AUR_HELPER != none && $FAMILY != arch ]] && die "--aur-helper is only for Arch Linux (the AUR)."

if [[ $EUID -eq 0 ]]; then
    IS_ROOT=1; SUDO=()
elif [[ $CONFIGS_ONLY -eq 1 ]]; then
    IS_ROOT=0; SUDO=(false)   # configs-only: nothing needs root
else
    IS_ROOT=0; SUDO=(sudo)
    if ! command -v sudo >/dev/null; then
        if command -v doas >/dev/null; then die "Run this installer as root: doas $0"
        else die "sudo is not installed. Run this installer as root instead (it can create your user)."; fi
    fi
fi

IS_LAPTOP=0
compgen -G "/sys/class/power_supply/BAT*" >/dev/null && IS_LAPTOP=1
HAS_BT=0
compgen -G "/sys/class/bluetooth/hci*" >/dev/null && HAS_BT=1
# NVIDIA: a card (PCI vendor 0x10de, display class 0x03xxxx), and whether
# NVIDIA's own driver is loaded (nouveau needs none of the tweaks).
NVIDIA_GPU=0; NVIDIA_DRIVER=0
for _d in /sys/bus/pci/devices/*; do
    [[ $(cat "$_d/vendor" 2>/dev/null) == 0x10de && $(cat "$_d/class" 2>/dev/null) == 0x03* ]] && NVIDIA_GPU=1
done
[[ -e /proc/driver/nvidia/version || -d /sys/module/nvidia_drm ]] && NVIDIA_DRIVER=1
# Test hooks (tests/sim): pretend to be different hardware.
IS_LAPTOP=${NOCTALIA_TEST_LAPTOP:-$IS_LAPTOP}; HAS_BT=${NOCTALIA_TEST_BT:-$HAS_BT}
NVIDIA_DRIVER=${NOCTALIA_TEST_NVIDIA:-$NVIDIA_DRIVER}; [[ $NVIDIA_DRIVER -eq 1 ]] && NVIDIA_GPU=1
# Displays: connector name, native size, highest refresh at that size (from
# the EDID) and a suggested scale, read from /sys/class/drm.
# Entries: "NAME|WIDTH|HEIGHT|REFRESH_mHz|SCALE"
OUTPUTS=()
_edid_dtd() {  # one 18-byte detailed timing at offset $1 of _EB; updates _BEST for _W x _H
    local o=$1 pc ha hb va vb r
    pc=$(( _EB[o] + _EB[o + 1] * 256 )); (( pc == 0 )) && return 1
    (( _EB[o + 17] & 128 )) && return 0   # interlaced
    ha=$(( _EB[o + 2] + ((_EB[o + 4] >> 4) << 8) )); hb=$(( _EB[o + 3] + ((_EB[o + 4] & 15) << 8) ))
    va=$(( _EB[o + 5] + ((_EB[o + 7] >> 4) << 8) )); vb=$(( _EB[o + 6] + ((_EB[o + 7] & 15) << 8) ))
    if (( ha == _W && va == _H && (ha + hb) * (va + vb) > 0 )); then
        r=$(( pc * 10000000 / ((ha + hb) * (va + vb)) ))   # mHz
        (( r > _BEST )) && _BEST=$r
    fi
    return 0
}
edid_info() {  # edid_info FILE WIDTH HEIGHT -> "WIDTH_CM REFRESH_mHz"
    local -a _EB; local _W=$2 _H=$3 _BEST=0 off k base d
    mapfile -t _EB < <(od -An -v -tu1 "$1" 2>/dev/null | tr -s ' ' '\n' | grep -v '^$')
    (( ${#_EB[@]} >= 128 )) || return 1
    for off in 54 72 90 108; do _edid_dtd "$off" || true; done
    for (( k = 1; k <= _EB[126]; k++ )); do   # CTA-861 extension blocks list more timings
        base=$(( 128 * k )); (( ${#_EB[@]} >= base + 128 )) || break
        (( _EB[base] == 2 )) || continue
        d=${_EB[base + 2]}; (( d >= 4 )) || continue
        for (( off = base + d; off + 18 <= base + 127; off += 18 )); do _edid_dtd "$off" || break; done
    done
    echo "${_EB[21]} $_BEST"
}
suggest_scale() {  # suggest_scale WIDTH_PX WIDTH_CM IS_LAPTOP_PANEL
    local dpi
    (( $2 > 0 )) || { echo 1; return; }
    dpi=$(( $1 * 254 / ($2 * 100) ))
    (( $3 )) && dpi=$(( dpi * 85 / 100 ))   # a laptop panel sits closer to your eyes
    if (( dpi < 125 )); then echo 1; elif (( dpi < 155 )); then echo 1.25; elif (( dpi < 185 )); then echo 1.5
    elif (( dpi < 215 )); then echo 1.75; else echo 2; fi
}
detect_outputs() {
    local root=${NOCTALIA_TEST_DRM:-/sys/class/drm} d name mode w h wcm r
    for d in "$root"/card*-*; do
        [[ -f $d/status && $(< "$d/status") == connected ]] || continue
        name=${d##*/}; name=${name#card*-}
        mode="$(head -n1 "$d/modes" 2>/dev/null)"
        [[ $mode =~ ^([0-9]+)x([0-9]+) ]] || continue
        w=${BASH_REMATCH[1]}; h=${BASH_REMATCH[2]}; wcm=0; r=0
        [[ -s $d/edid ]] && { read -r wcm r < <(edid_info "$d/edid" "$w" "$h") || true; }
        OUTPUTS+=("$name|$w|$h|${r:-0}|$(suggest_scale "$w" "${wcm:-0}" "$([[ $name == eDP* || $name == LVDS* ]] && echo 1 || echo 0)")")
    done
    true
}
detect_outputs

# Desktop services (NetworkManager, Bluetooth, power profiles) are enabled
# on the systemd distributions the installer fully supports.
SERVICES_DISTRO=0
[[ $HAS_SYSTEMD -eq 1 && $CONFIGS_ONLY -eq 0 ]] && case $FAMILY in arch|fedora|opensuse|debian) SERVICES_DISTRO=1 ;; esac
[[ $SERVICES_DISTRO -eq 1 ]] || SERVICES=0
[[ $NVIDIA_DRIVER -eq 1 && $CONFIGS_ONLY -eq 0 ]] || NVIDIA_FIX=0

CURRENT_DM="$(basename "$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null)" 2>/dev/null || true)"
[[ $CURRENT_DM == "display-manager.service" || $CURRENT_DM == "greetd.service" ]] && CURRENT_DM=""

HAVE_TTY=0
{ : </dev/tty >/dev/tty; } 2>/dev/null && HAVE_TTY=1

if [[ $IS_ROOT -eq 0 && $CONFIGS_ONLY -eq 0 && $DRY_RUN -eq 0 ]]; then
    if [[ $UNINSTALL -eq 1 ]]; then info "Administrator rights are needed to undo system changes."
    else info "Administrator rights are needed to install packages."; fi
    sudo -v </dev/tty || die "sudo authentication failed."
    sudo -n rm -f "$SUDOERS_TMP"   # left behind by an installer that was killed
    ( while kill -0 $$ 2>/dev/null; do sudo -n true; sleep 45; done ) 2>/dev/null &
    KEEPALIVE_PID=$!
fi

# Which compositors can be installed here (checked once, before the UI).
declare -A COMP_OK COMP_WHY
check_comp_availability() {
    local row id pk aur main
    for row in "${COMP_TABLE[@]}"; do
        id=${row%%|*}
        if [[ $CONFIGS_ONLY -eq 1 ]]; then COMP_OK[$id]=1; continue; fi
        pk="$(comp_repo_pkgs "$id")"; aur="$(comp_aur_pkgs "$id")"
        main=${pk%% *}
        if [[ -n $aur ]]; then COMP_OK[$id]=1
        elif [[ -z $main ]]; then COMP_OK[$id]=0; COMP_WHY[$id]="not packaged for $FAMILY_LABEL"
        elif pkg_ok "$main"; then COMP_OK[$id]=1
        else COMP_OK[$id]=0; COMP_WHY[$id]="$main isn't in your repositories"; fi
    done
}

# =====================================================================
#  Noctalia theme
#  Colors from Noctalia's built-in "Noctalia" palette (the softer one
#  from Noctalia 5.6).
# =====================================================================
#            role        hex     console slot
THEME=(      surface    15162e  0
             error      ed8296  1
             tertiary   a0ddc0  2
             primary    f7e9a8  3
             dim        a5a7c6  4
             secondary  b3b8ed  5
             outline    3e4166  6
             text       ece9f4  7 )

IS_CONSOLE=0
[[ ${TERM:-} == linux ]] && IS_CONSOLE=1

declare -A HEX SLOT
for ((i = 0; i < ${#THEME[@]}; i += 3)); do
    HEX[${THEME[i]}]=${THEME[i+1]}; SLOT[${THEME[i]}]=${THEME[i+2]}
done

fg() { if [[ $IS_CONSOLE -eq 1 ]]; then printf '\e[3%dm' "${SLOT[$1]}"
       else local h=${HEX[$1]}; printf '\e[38;2;%d;%d;%dm' "0x${h:0:2}" "0x${h:2:2}" "0x${h:4:2}"; fi; }
bg() { if [[ $IS_CONSOLE -eq 1 ]]; then printf '\e[4%dm' "${SLOT[$1]}"
       else local h=${HEX[$1]}; printf '\e[48;2;%d;%d;%dm' "0x${h:0:2}" "0x${h:2:2}" "0x${h:4:2}"; fi; }

R=$'\e[0m'; B=$'\e[1m'; EL=$'\e[K'

setup_theme() {
    P="$(fg primary)"; S="$(fg secondary)"; T="$(fg tertiary)"; E="$(fg error)"
    D="$(fg dim)"; O="$(fg outline)"; X="$(fg text)"
    BP="$(bg primary)"; BS="$(bg secondary)"; BO="$(bg outline)"; ON="$(fg surface)"

    if [[ $IS_CONSOLE -eq 1 ]]; then
        # The kernel console's font only has CP437-style glyphs.
        SYM_DONE="√"; SYM_CUR="►"; SYM_TODO="·"; SYM_BUL="•"; SYM_FAIL="x"
        SYM_ARROW="»"; SYM_MOON=""; SYM_ON="■"; SYM_OFF="·"
        BX=(┌ ┐ └ ┘ ─ │); SPIN=('|' '/' '-' '\'); BAR_ON="█"; BAR_OFF="░"
        # Repaint the console palette with Noctalia (bright slots = same colors,
        # since the console shows bold text in the bright slot).
        local i role
        for role in surface error tertiary primary dim secondary outline text; do
            i=${SLOT[$role]}
            printf '\e]P%X%s\e]P%X%s' "$i" "${HEX[$role]}" "$((i + 8))" "${HEX[$role]}" >/dev/tty
        done
    else
        SYM_DONE="✓"; SYM_CUR="●"; SYM_TODO="○"; SYM_BUL="•"; SYM_FAIL="✗"
        SYM_ARROW="›"; SYM_MOON="☾ "; SYM_ON="◉"; SYM_OFF="○"
        BX=(╭ ╮ ╰ ╯ ─ │); SPIN=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏); BAR_ON="━"; BAR_OFF="━"
        # Ask xterm-compatible terminals to use Noctalia's surface/text colors.
        printf '\e]11;#%s\a\e]10;#%s\a' "${HEX[surface]}" "${HEX[text]}" >/dev/tty
    fi
}

ui_restore() {
    printf '\e[0m\e[?25h' >/dev/tty 2>/dev/null || true
    if [[ $IS_CONSOLE -eq 1 ]]; then printf '\e]R' >/dev/tty 2>/dev/null || true
    else printf '\e]110\a\e]111\a' >/dev/tty 2>/dev/null || true; fi
    printf '\e[H\e[2J' >/dev/tty 2>/dev/null || true
}

# ---------- drawing primitives ----------
COLS=80; ROWS=24
out()  { printf '%s' "$*" >/dev/tty; }
at()   { printf '\e[%d;%dH' "$1" "$2" >/dev/tty; }
cls()  { printf '\e[0m\e[H\e[2J' >/dev/tty; }
vlen() { local s; s="$(printf '%s' "$1" | sed 's/\x1b\[[0-9;]*m//g')"; echo "${#s}"; }
rep()  { local s="" i; for ((i = 0; i < $2; i++)); do s+="$1"; done; printf '%s' "$s"; }
pill() { printf '%s%s%s %s %s' "$2" "${3:-$ON}" "$B" "$1" "$R"; }   # pill TEXT BG_ESC [FG_ESC]

# Step tracker shown under the header.
STEPS=()
build_steps() {
    STEPS=(Welcome)
    [[ $IS_ROOT -eq 1 ]] && STEPS+=(User)
    STEPS+=(Desktop Extras Apps Hardware Review Install)
}

header() {  # header CURRENT_STEP_NAME
    local cur="$1" line="" name state seen=0 GAP="  " total=0
    for name in "${STEPS[@]}"; do total=$(( total + ${#name} + 4 )); done
    (( total > COLS - 4 )) && GAP=" "   # tighten the tracker on narrow screens
    at 2 3; out "${P}${B}${SYM_MOON}noctalia${R} ${S}${B}desktop${R}"
    local right="installer · ${FAMILY_LABEL}"
    (( ${#right} > COLS / 2 )) && right="${right:0:$(( COLS / 2 - 3 ))}..."
    at 2 $(( COLS - ${#right} - 2 )); out "${D}${right}${R}"
    at 3 3; out "${O}$(rep "─" $(( COLS - 4 )))${R}"
    for name in "${STEPS[@]}"; do
        if [[ $name == "$cur" ]]; then state=cur; seen=1
        elif [[ $seen -eq 0 ]]; then state="done"   # also: every step when $cur isn't a step
        else state=todo; fi
        case $state in
            done) line+="${T}${SYM_DONE}${R} ${D}${name}${R}${GAP}" ;;
            cur)  line+="${P}${SYM_CUR}${R} ${X}${B}${name}${R}${GAP}" ;;
            todo) line+="${O}${SYM_TODO}${R} ${D}${name}${R}${GAP}" ;;
        esac
    done
    at 4 3; out "$line"
}

footer() {  # footer "key" "label" ["key" "label" ...]
    local line=""
    while (( $# )); do line+="${P}${B}$1${R} ${D}$2${R}    "; shift 2; done
    out $'\e7'; at "$ROWS" 3; out "$line"; out $'\e8'   # save/restore cursor
}

screen() {  # screen STEP "Title" "Subtitle"
    cls; header "$1"
    at 6 3; out "${X}${B}$2${R}"
    [[ -n ${3:-} ]] && { at 7 3; out "${D}$3${R}"; }
    at 9 1
}

card() {  # card ROW "line" "line" ...   (outline border, 2-col padding)
    local row=$1; shift
    local w=$(( COLS - 6 )) l pad
    at "$row" 3; out "${O}${BX[0]}$(rep "${BX[4]}" $(( w - 2 )))${BX[1]}${R}"
    for l in "$@"; do
        row=$((row + 1)); pad=$(( w - 4 - $(vlen "$l") )); (( pad < 0 )) && pad=0
        at "$row" 3; out "${O}${BX[5]}${R} ${l}$(rep " " "$pad") ${O}${BX[5]}${R}"
    done
    row=$((row + 1))
    at "$row" 3; out "${O}${BX[2]}$(rep "${BX[4]}" $(( w - 2 )))${BX[3]}${R}"
}

err_line() { at 8 3; out "${E}${SYM_FAIL} $1${R}"; }

# ---------- keyboard input ----------
# Prints one of: up down left right home end enter esc space tab backspace
# delete other, or "char:X" for a printable character.
read_key() {
    local k r1="" r2="" r3=""
    IFS= read -rsn1 k </dev/tty || { echo esc; return; }
    case $k in
        $'\e')
            IFS= read -rsn1 -t 0.05 r1 </dev/tty || { echo esc; return; }   # lone Esc
            if [[ $r1 == "[" || $r1 == "O" ]]; then
                IFS= read -rsn1 -t 0.05 r2 </dev/tty || true
                case $r2 in
                    A) echo up ;; B) echo down ;; C) echo right ;; D) echo left ;;
                    H) echo home ;; F) echo end ;;
                    [0-9])
                        IFS= read -rsn1 -t 0.05 r3 </dev/tty || true
                        case "$r2$r3" in
                            1~|7~) echo home ;; 4~|8~) echo end ;; 3~) echo delete ;;
                            *) while IFS= read -rsn1 -t 0.01 _ </dev/tty; do :; done; echo other ;;
                        esac ;;
                    *) echo other ;;
                esac
            else
                echo other
            fi ;;
        "")              echo enter ;;
        " ")             echo space ;;
        $'\t')           echo tab ;;
        $'\x7f'|$'\b')   echo backspace ;;
        *)               printf 'char:%s\n' "$k" ;;
    esac
}

cancelled() {
    ui_restore; UI=plain   # UI=plain: the exit trap must not clear the screen again
    echo "Installer cancelled. No changes were made to your system configuration."
    exit 0
}

hide_cursor() { printf '\e[?25l' >/dev/tty; }
show_cursor() { printf '\e[?25h' >/dev/tty; }

# Key hints, with Backspace shown the way the console font can draw it.
BKSP_KEY="⌫"
nav_footer() {  # nav_footer [extra key label ...] — adds move / back / quit
    local extra=("$@")
    footer "↑↓" "move" "${extra[@]}" "$BKSP_KEY" "back" "esc" "quit"
}

# Info screens: Enter continues, Backspace goes back (returns 2), Esc quits.
press_continue() {  # press_continue ROW [label] [allow_back=1]
    local allow_back=${3:-1}
    at "$1" 3; out "$(pill "${2:-Continue}" "$BP")"
    if [[ $INSTALL_STARTED -eq 1 ]]; then footer "enter" "continue"
    elif [[ $allow_back -eq 1 ]]; then footer "enter" "continue" "$BKSP_KEY" "back" "esc" "quit"
    else footer "enter" "continue" "esc" "quit"; fi
    hide_cursor
    while true; do
        case "$(read_key)" in
            enter) show_cursor; return 0 ;;
            esc)   show_cursor; [[ $INSTALL_STARTED -eq 0 ]] && cancelled; return 0 ;;
            backspace|left) [[ $INSTALL_STARTED -eq 0 && $allow_back -eq 1 ]] && { show_cursor; return 2; } ;;
        esac
    done
}

# ---------- list widgets ----------
# Items are "name|description|value". The choice is left in ANSWER.
#   return 0 = chosen, 2 = back (Backspace / ←); Esc quits the installer.
ANSWER=""
fit() {  # fit TEXT MAX — shorten to MAX columns
    local t=$1 m=$2
    (( ${#t} <= m )) && { printf '%s' "$t"; return; }
    if [[ $IS_CONSOLE -eq 1 ]]; then printf '%s..' "${t:0:m-2}"; else printf '%s…' "${t:0:m-1}"; fi
}

_items_parse() {  # fills _NAME _DESC _VAL _OFF and _W (name column width)
    _NAME=(); _DESC=(); _VAL=(); _OFF=(); _W=0
    local it n d v x
    for it in "$@"; do
        IFS='|' read -r n d v x <<< "$it"
        _NAME+=("$n"); _DESC+=("$d"); _VAL+=("$v"); _OFF+=("${x:-0}")
        (( ${#n} > _W )) && _W=${#n}
    done
    # descriptions: whatever fits after "› ◉ name  " on this screen
    local i max=$(( COLS - 4 - 4 - _W - 2 - 1 ))
    for i in "${!_DESC[@]}"; do _DESC[i]="$(fit "${_DESC[i]}" "$max")"; done
}

menu() {  # menu ROW CURRENT_VALUE item...   (item 4th field "1" = greyed out)
    local row=$1 cur=$2; shift 2
    _items_parse "$@"
    local n=${#_VAL[@]} i sel=0 k line top=0
    # Scroll when the list is taller than the space above the footer.
    local h=$(( ROWS - row - 3 )); (( h > n )) && h=$n; (( h < 3 )) && h=3
    for i in "${!_VAL[@]}"; do [[ ${_VAL[i]} == "$cur" ]] && sel=$i; done
    hide_cursor
    while true; do
        (( sel < top )) && top=$sel
        (( sel >= top + h )) && top=$(( sel - h + 1 ))
        for (( i = top; i < top + h && i < n; i++ )); do
            if (( _OFF[i] )); then
                line="$( (( i == sel )) && printf '%s' "${P}${SYM_ARROW}${R}" || printf ' ')"
                line+=" ${O}$(printf "%-${_W}s" "${_NAME[i]}")  ${_DESC[i]}${R}"
            elif (( i == sel )); then
                line="${P}${B}${SYM_ARROW}${R} ${P}${B}$(printf "%-${_W}s" "${_NAME[i]}")${R}  ${X}${_DESC[i]}${R}"
            else
                line="  ${X}$(printf "%-${_W}s" "${_NAME[i]}")${R}  ${D}${_DESC[i]}${R}"
            fi
            at $(( row + i - top )) 3; out "${line}${EL}"
        done
        if (( n > h )); then   # scroll hint under the list
            local more=""
            (( top > 0 )) && more+="↑ ${top} more  "
            (( top + h < n )) && more+="↓ $(( n - top - h )) more"
            at $(( row + h )) 5; out "${D}${more}${R}${EL}"
        fi
        k="$(read_key)"
        case $k in
            up)    sel=$(( (sel - 1 + n) % n )) ;;
            down|tab) sel=$(( (sel + 1) % n )) ;;
            home)  sel=0 ;;
            end)   sel=$(( n - 1 )) ;;
            enter|right)
                if (( _OFF[sel] )); then err_line "${_NAME[sel]}: ${_DESC[sel]}"; continue; fi
                at 8 3; out "$EL"
                ANSWER=${_VAL[sel]}; show_cursor; return 0 ;;
            backspace|left) [[ $INSTALL_STARTED -eq 0 ]] && { show_cursor; return 2; } ;;
            esc)   show_cursor; [[ $INSTALL_STARTED -eq 1 ]] && return 1; cancelled ;;
        esac
    done
}

# Multi-select. MIN=1: Enter with nothing ticked picks the highlighted item.
# ANSWER = ticked values, space separated, in list order.
checklist() {  # checklist ROW "ticked values (space separated)" MIN item...
    local row=$1 ticked=" $2 " min=$3; shift 3
    _items_parse "$@"
    local n=${#_VAL[@]} i sel=0 k line box on=()
    for i in "${!_VAL[@]}"; do [[ $ticked == *" ${_VAL[i]} "* && ${_OFF[i]} -eq 0 ]] && on[i]=1 || on[i]=0; done
    local note_row=$(( row + n + 1 ))
    hide_cursor
    while true; do
        for i in "${!_VAL[@]}"; do
            if (( on[i] )); then box="${S}${B}${SYM_ON}${R}"; else box="${O}${SYM_OFF}${R}"; fi
            if (( _OFF[i] )); then
                line="$( (( i == sel )) && printf '%s' "${P}${SYM_ARROW}${R}" || printf ' ')"
                line+=" ${O}${SYM_OFF}${R} ${O}$(printf "%-${_W}s" "${_NAME[i]}")  ${_DESC[i]}${R}"
            elif (( i == sel )); then
                line="${P}${B}${SYM_ARROW}${R} ${box} ${P}${B}$(printf "%-${_W}s" "${_NAME[i]}")${R}  ${X}${_DESC[i]}${R}"
            elif (( on[i] )); then
                line="  ${box} ${S}$(printf "%-${_W}s" "${_NAME[i]}")${R}  ${D}${_DESC[i]}${R}"
            else
                line="  ${box} ${X}$(printf "%-${_W}s" "${_NAME[i]}")${R}  ${D}${_DESC[i]}${R}"
            fi
            at $(( row + i )) 3; out "${line}${EL}"
        done
        k="$(read_key)"
        case $k in
            up)    sel=$(( (sel - 1 + n) % n )) ;;
            down|tab) sel=$(( (sel + 1) % n )) ;;
            home)  sel=0 ;;
            end)   sel=$(( n - 1 )) ;;
            space|char:x)
                if (( _OFF[sel] )); then at "$note_row" 3; out "${E}${SYM_FAIL} ${_NAME[sel]}: ${_DESC[sel]}${R}${EL}"
                else on[sel]=$(( 1 - on[sel] )); fi ;;
            enter|right)
                local count=0; for i in "${!_VAL[@]}"; do (( on[i] )) && count=$((count + 1)); done
                if (( min > 0 && count == 0 )); then   # nothing ticked: take the highlighted one
                    if (( _OFF[sel] )); then
                        at "$note_row" 3; out "${E}${SYM_FAIL} ${_NAME[sel]}: ${_DESC[sel]}. Pick another one.${R}${EL}"; continue
                    fi
                    on[sel]=1
                fi
                ANSWER=""
                for i in "${!_VAL[@]}"; do (( on[i] )) && ANSWER+="${_VAL[i]} "; done
                ANSWER=${ANSWER% }
                show_cursor; return 0 ;;
            backspace|left) show_cursor; return 2 ;;
            esc)   show_cursor; cancelled ;;
        esac
    done
}

# Text field. Backspace edits; Backspace on an empty field goes back.
text_input() {  # text_input ROW INITIAL PLACEHOLDER [mask]
    local row=$1 text=$2 ph=$3 mask=${4:-0} k shown
    show_cursor
    while true; do
        if [[ -z $text ]]; then shown="${D}${ph}${R}"
        elif [[ $mask -eq 1 ]]; then shown="${X}$(rep "${SYM_BUL}" ${#text})${R}"
        else shown="${X}${text}${R}"; fi
        at "$row" 3; out "${P}${B}${SYM_ARROW}${R} ${shown}${EL}"
        # put the terminal cursor at the end of the typed text
        if [[ -z $text ]]; then at "$row" 5; else at "$row" $(( 5 + ${#text} )); fi
        k="$(read_key)"
        case $k in
            char:*) (( ${#text} < 64 )) && text+="${k#char:}" ;;
            space)  [[ $mask -eq 1 ]] && (( ${#text} < 64 )) && text+=" " ;;
            backspace)
                if [[ -z $text ]]; then return 2; fi
                text=${text%?} ;;
            enter)  ANSWER=$text; return 0 ;;
            esc)    cancelled ;;
        esac
    done
}

# ---------- UI setup ----------
init_ui() {
    [[ $ASSUME_YES -eq 1 || $NO_TUI -eq 1 || $HAVE_TTY -eq 0 ]] && return 0
    read -r ROWS COLS < <(stty size </dev/tty 2>/dev/null || echo "24 80")
    if (( ROWS < 22 || COLS < 76 )); then
        warn "Terminal is ${COLS}x${ROWS}; the installer UI needs at least 76x22 — using plain prompts."
        return 0
    fi
    # Make sure bash handles the UI's UTF-8 characters.
    if grep -qi '^c\.utf-\?8$' < <(locale -a 2>/dev/null); then export LC_ALL=C.UTF-8; fi
    UI=tui
    setup_theme
    [[ $IS_CONSOLE -eq 1 ]] && BKSP_KEY="bksp"
    build_steps
}

# ---------- TUI pages ----------
# Each page returns 0 = next, 2 = back, 3 = not shown (skip in the same direction).
existing_users() { getent passwd | awk -F: '$3>=1000 && $3<60000 && $7 !~ /(nologin|false)$/ {print $1}'; }

p_welcome() {
    screen "Welcome" "" ""
    at 7 5;  out "${P}${B}█▄ █ █▀█ █▀▀ ▀█▀ ▄▀█ █   █ ▄▀█${R}"
    at 8 5;  out "${P}${B}█ ▀█ █▄█ █▄▄  █  █▀█ █▄▄ █ █▀█${R}"
    at 10 5; out "${X}A complete Noctalia v5 desktop on the compositor you choose.${R}"
    local laptop dm
    [[ $IS_LAPTOP -eq 1 ]] && laptop="$(pill laptop "$BS")" || laptop="$(pill desktop "$BS")"
    [[ -n $CURRENT_DM ]] && dm="$(pill "$CURRENT_DM" "$BO" "$X")" || dm="$(pill "no login manager" "$BO" "$X")"
    local lines=(
        "${P}${SYM_BUL}${R} ${X}Noctalia v5${R}       ${D}bar, launcher, notifications, lock${R}"
        "${P}${SYM_BUL}${R} ${X}8 compositors${R}     ${D}niri, Hyprland, Sway, Scroll, Mango, Labwc,${R}"
        "                    ${D}Umbriel or KDE Plasma, each preconfigured${R}"
    )
    if [[ $CONFIGS_ONLY -eq 1 ]]; then
        lines+=("${P}${SYM_BUL}${R} ${X}Configs only${R}      ${D}you install the packages yourself${R}")
    else
        [[ $GREETER_DISTRO -eq 1 ]] && lines+=("${P}${SYM_BUL}${R} ${X}Noctalia Greeter${R}  ${D}optional login screen (greetd)${R}")
        if [[ $FAMILY == arch ]]; then lines+=("${P}${SYM_BUL}${R} ${X}yay or paru${R}       ${D}optional AUR helper${R}")
        else lines+=("${P}${SYM_BUL}${R} ${X}Packages${R}          ${D}from ${FAMILY_LABEL} and Noctalia's repository${R}"); fi
    fi
    card 12 "${lines[@]}"
    at 19 5; out "${D}Detected${R}  $(pill "$FAMILY_LABEL" "$BP") ${laptop} ${dm}"
    if [[ $CONFIGS_ONLY -eq 1 ]]; then
        at 20 5; out "${P}Configs only:${R} ${D}${FAMILY_NOTE:0:$(( COLS - 22 ))}${R}"
    fi
    at 21 5; out "${D}Nothing changes until you confirm the review.${R}"
    press_continue 22 "Get started" 0
}

USER_PRESET=0   # --user=NAME for an existing user: no user pages
p_user() {
    [[ $IS_ROOT -eq 1 && $USER_PRESET -eq 0 ]] || return 3
    local users opts=() u cur
    mapfile -t users < <(existing_users)
    for u in "${users[@]}"; do opts+=("$u|existing user|$u"); done
    opts+=("Create a new user|added to wheel · sudo enabled|+new")
    cur=$TARGET_USER; [[ $CREATE_USER -eq 1 ]] && cur="+new"
    screen "User" "Who is this desktop for?" "You're running as root. Pick a user, or create one."
    nav_footer "enter" "select"
    menu 9 "$cur" "${opts[@]}" || return 2
    if [[ $ANSWER == "+new" ]]; then
        [[ $CREATE_USER -eq 0 ]] && TARGET_USER=""
        CREATE_USER=1
    else
        CREATE_USER=0; TARGET_USER=$ANSWER
    fi
}

p_newname() {
    [[ $CREATE_USER -eq 1 ]] || return 3
    local errmsg=""
    while true; do
        screen "User" "Create a user" "Lowercase letters, digits, - or _. Gets sudo via the wheel group."
        [[ -n $errmsg ]] && err_line "$errmsg"
        footer "enter" "continue" "$BKSP_KEY" "back (when empty)" "esc" "quit"
        text_input 9 "$TARGET_USER" "username" || return 2
        if [[ ! $ANSWER =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then errmsg="'$ANSWER' isn't a valid username."; TARGET_USER=$ANSWER
        elif id "$ANSWER" &>/dev/null; then errmsg="'$ANSWER' already exists."; TARGET_USER=$ANSWER
        else TARGET_USER=$ANSWER; return 0; fi
    done
}

p_newpass() {
    [[ $CREATE_USER -eq 1 ]] || return 3
    local errmsg="" p1 p2
    while true; do
        screen "User" "Password for $TARGET_USER" "Type it twice. Only dots are shown."
        [[ -n $errmsg ]] && err_line "$errmsg"
        footer "enter" "continue" "$BKSP_KEY" "back (when empty)" "esc" "quit"
        at 9 3; out "${D}Password${R}"
        text_input 10 "" "password" 1 || return 2
        p1=$ANSWER
        at 12 3; out "${D}Repeat${R}"
        if ! text_input 13 "" "repeat password" 1; then errmsg=""; continue; fi   # back to the first field
        p2=$ANSWER
        if [[ -z $p1 ]]; then errmsg="The password can't be empty."
        elif [[ $p1 != "$p2" ]]; then errmsg="The passwords didn't match."
        else NEW_USER_PASS=$p1; return 0; fi
    done
}

p_desktop() {
    local opts=() row id name aur desc
    for row in "${COMP_TABLE[@]}"; do
        IFS='|' read -r id name _ aur _ desc <<< "$row"
        [[ -n $(comp_aur_pkgs "$id") ]] && desc+="  (AUR)"
        if [[ ${COMP_OK[$id]:-1} -eq 1 ]]; then opts+=("$name|$desc|$id|0")
        else opts+=("$name|${COMP_WHY[$id]}|$id|1"); fi
    done
    local sub="Space ticks one or more. Enter alone picks the highlighted one."
    [[ $CONFIGS_ONLY -eq 1 ]] && sub="Configs only on $FAMILY_LABEL: install the compositor yourself."
    screen "Desktop" "Choose your compositor" "$sub"
    nav_footer "space" "tick" "enter" "continue"
    local keep=() c
    for c in "${COMPS[@]}"; do [[ ${COMP_OK[$c]:-1} -eq 1 ]] && keep+=("$c"); done
    checklist 9 "${keep[*]}" 1 "${opts[@]}" || return 2
    read -ra COMPS <<< "$ANSWER"
    lid_supported || LID_FIX=0
}

p_extras() {
    local opts=() ticked=""
    if [[ $GREETER_DISTRO -eq 1 && $CONFIGS_ONLY -eq 0 ]]; then opts+=("Noctalia Greeter|login screen with greetd|greeter")
    else INSTALL_GREETER=0; fi
    opts+=(
        "Bar preset|floating · blurred · custom widgets|bar"
        "Wallpapers|6 wallpapers in Noctalia's colours|walls"
        "Type-to-launch|type in the overview to open the launcher|launch"
        "Polkit agent|Noctalia asks for app passwords|polkit"
        "File manager and browser|apps for Mod+E and Mod+B|apps"
    )
    [[ $IS_LAPTOP -eq 1 && $HAS_SYSTEMD -eq 1 && $CONFIGS_ONLY -eq 0 ]] && lid_supported && opts+=("Lid lock|lock before suspend on lid close|lid")
    [[ $SERVICES_DISTRO -eq 1 ]] && opts+=("Desktop services|NetworkManager, Bluetooth, power profiles|services")
    [[ $NVIDIA_DRIVER -eq 1 && $CONFIGS_ONLY -eq 0 ]] && opts+=("NVIDIA tweaks|modesetting and niri's VRAM fix|nvidia")
    [[ $INSTALL_GREETER -eq 1 ]] && ticked+="greeter "
    [[ $BAR_PRESET -eq 1 ]] && ticked+="bar "
    [[ $WALLPAPERS_ON -eq 1 ]] && ticked+="walls "
    [[ $TYPE_TO_LAUNCH -eq 1 ]] && ticked+="launch "
    [[ $POLKIT_AGENT -eq 1 ]] && ticked+="polkit "
    [[ $INSTALL_APPS -eq 1 ]] && ticked+="apps "
    [[ $LID_FIX -eq 1 ]] && ticked+="lid "
    [[ $SERVICES -eq 1 ]] && ticked+="services "
    [[ $NVIDIA_FIX -eq 1 ]] && ticked+="nvidia "
    local sub="Noctalia, portals, audio, fonts and a terminal are always installed."
    [[ $CONFIGS_ONLY -eq 1 ]] && sub="Configs only: these settings go into the configs written."
    screen "Extras" "Choose your extras" "$sub"
    nav_footer "space" "toggle" "enter" "continue"
    checklist 9 "$ticked" 0 "${opts[@]}" || return 2
    INSTALL_GREETER=0; TYPE_TO_LAUNCH=0; POLKIT_AGENT=0; INSTALL_APPS=0; LID_FIX=0; BAR_PRESET=0; WALLPAPERS_ON=0; SERVICES=0; NVIDIA_FIX=0
    local v
    for v in $ANSWER; do
        case $v in
            greeter) INSTALL_GREETER=1 ;; launch) TYPE_TO_LAUNCH=1 ;; polkit) POLKIT_AGENT=1 ;; bar) BAR_PRESET=1 ;; walls) WALLPAPERS_ON=1 ;;
            apps) INSTALL_APPS=1 ;; lid) LID_FIX=1 ;; services) SERVICES=1 ;; nvidia) NVIDIA_FIX=1 ;;
        esac
    done
}

p_wallpaper() {
    [[ $WALLPAPERS_ON -eq 1 ]] || return 3
    local opts=() row id desc
    for row in "${WALLPAPER_TABLE[@]}"; do
        IFS='|' read -r id desc <<< "$row"
        opts+=("${id^}|$desc|$id")
    done
    screen "Extras" "Wallpaper" "All six go to ~/Pictures/Wallpapers; pick the one to start with."
    nav_footer "enter" "select"
    menu 9 "$WALLPAPER" "${opts[@]}" || return 2
    WALLPAPER=$ANSWER
}

p_aur() {
    [[ $FAMILY == arch ]] || { AUR_HELPER=none; return 3; }
    local sub opts=() cur errmsg=""
    if needs_aur; then sub="$(aur_comp_names) is only in the AUR, so it needs a helper."
    else sub="Optional. AUR browsers use it; without one they come from Flathub."; fi
    [[ -n $EXISTING_HELPER ]] && opts+=("Use installed $EXISTING_HELPER|already on this system|$EXISTING_HELPER")
    [[ $EXISTING_HELPER != paru ]] && opts+=("paru|fast · written in Rust|paru")
    [[ $EXISTING_HELPER != yay ]] && opts+=("yay|popular · written in Go|yay")
    opts+=("None|skip the AUR|none")
    cur=$AUR_HELPER; [[ $cur == auto ]] && cur="$(default_helper)"
    while true; do
        screen "Extras" "AUR helper" "$sub"
        [[ -n $errmsg ]] && err_line "$errmsg"
        nav_footer "enter" "select"
        menu 9 "$cur" "${opts[@]}" || return 2
        if [[ $ANSWER == none ]] && needs_aur; then
            errmsg="$(aur_comp_names) needs a helper. Pick one, or go back and untick it."
            cur=none; continue
        fi
        AUR_HELPER=$ANSWER; return 0
    done
}

p_term() {
    screen "Apps" "Terminal" "Opens with Mod+Return. Always installed."
    nav_footer "enter" "select"
    menu 9 "$TERM_APP" \
        "Alacritty|fast and simple · GPU accelerated|alacritty" \
        "Kitty|GPU · tabs · inline images|kitty" \
        "Foot|tiny and Wayland-native|foot" \
        "Ghostty|modern and GPU accelerated|ghostty" \
        "WezTerm|GPU with a built-in multiplexer|wezterm" || return 2
    TERM_APP=$ANSWER
}

p_fm() {
    [[ $INSTALL_APPS -eq 1 ]] || return 3
    if [[ ${FM_SCANNED:-0} -eq 0 && $CONFIGS_ONLY -eq 0 ]]; then
        screen "Apps" "File manager" "Checking which file managers $FAMILY_LABEL packages…"
    fi
    fm_scan; fm_resolve
    local opts=() row id name desc
    for row in "${FM_TABLE[@]}"; do
        IFS='|' read -r id name desc _ <<< "$row"
        if [[ -n ${FM_PKG[$id]} ]]; then opts+=("$name|$desc|$id|0")
        elif [[ $id == luciole ]]; then opts+=("$name|not packaged for $FAMILY_LABEL|$id|1")
        else opts+=("$name|not in your repositories|$id|1"); fi
    done
    opts+=("None|leave Mod+E unbound|none|0")
    local cur=$FM_APP
    [[ $cur == luciole && -z ${FM_PKG[luciole]} ]] && cur=nautilus
    [[ $cur != none && -z ${FM_PKG[$cur]:-} ]] && cur=none
    screen "Apps" "File manager" "Opens with Mod+E. Terminal ones open in $(printf '%s' "$TERM_APP")."
    nav_footer "enter" "select"
    menu 9 "$cur" "${opts[@]}" || return 2
    FM_APP=$ANSWER
}

p_browser() {
    [[ $INSTALL_APPS -eq 1 ]] || return 3
    local opts=() row id name desc src tag
    for row in "${BROWSER_TABLE[@]}"; do
        IFS='|' read -r id name desc _ <<< "$row"
        tag=""
        if [[ $CONFIGS_ONLY -eq 0 ]]; then
            src="$(browser_source "$id")"
            case $src in
                aur) tag="  (AUR)" ;;
                flatpak) tag="  (Flathub)"; [[ $id == mullvad ]] && tag="  (Flathub, unofficial)" ;;
            esac
        fi
        opts+=("$name|$desc$tag|$id")
    done
    opts+=("None|leave Mod+B unbound|none")
    screen "Apps" "Browser" "Opens with Mod+B. Your distribution's package is used when there is one."
    nav_footer "enter" "select"
    menu 9 "$BROWSER_APP" "${opts[@]}" || return 2
    BROWSER_APP=$ANSWER
}

p_theme() {
    local opts=() row id name label desc
    for row in "${THEME_TABLE[@]}"; do
        IFS='|' read -r id name label desc <<< "$row"
        [[ $id == wallpaper && $WALLPAPERS_ON -eq 0 ]] && desc="colours generated from Noctalia's default wallpaper"
        opts+=("$label|$desc|$id")
    done
    screen "Extras" "Colour theme" "Noctalia, window borders, apps and the terminal. Change it later in Settings."
    nav_footer "enter" "select"
    menu 9 "$COLOR_THEME" "${opts[@]}" || return 2
    COLOR_THEME=$ANSWER
}
p_look() {
    local opts=(
        "App theme|dark GTK and Qt apps in the theme's colours · icons · cursor|apptheme"
        "Blur behind apps|see-through terminal and file manager · frosted glass|see"
        "Fonts|Inter for the interface · JetBrains Mono Nerd Font|fonts"
        "Folders|Documents, Downloads, Music, Pictures, Videos…|dirs"
        "Profile picture|Noctalia's owl · keeps a picture you already have|avatar"
        "DT's wallpapers|hundreds more from gitlab.com/dwt1 · large download|dtwalls"
    ) ticked=""
    [[ $CONFIGS_ONLY -eq 0 ]] && opts+=("Flathub|Flatpak apps from flathub.org|flathub")
    [[ $DARK_APPS -eq 1 ]] && ticked+="apptheme "
    [[ $SEE_THROUGH -eq 1 ]] && ticked+="see "
    [[ $FONTS -eq 1 ]] && ticked+="fonts "
    [[ $USER_DIRS -eq 1 ]] && ticked+="dirs "
    [[ $AVATAR -eq 1 ]] && ticked+="avatar "
    [[ $DT_WALLS -eq 1 ]] && ticked+="dtwalls "
    [[ $FLATHUB -eq 1 ]] && ticked+="flathub "
    screen "Extras" "Finishing touches" "So apps match the desktop from the first login."
    nav_footer "space" "toggle" "enter" "continue"
    checklist 9 "$ticked" 0 "${opts[@]}" || return 2
    DARK_APPS=0; FONTS=0; USER_DIRS=0; FLATHUB=0; AVATAR=0; DT_WALLS=0; SEE_THROUGH=0
    local v
    for v in $ANSWER; do
        case $v in apptheme) DARK_APPS=1 ;; see) SEE_THROUGH=1 ;; fonts) FONTS=1 ;; dirs) USER_DIRS=1 ;; flathub) FLATHUB=1 ;; avatar) AVATAR=1 ;; dtwalls) DT_WALLS=1 ;; esac
    done
}
switch_label() {
    case $KB_SWITCH in alt-shift) echo "Alt+Shift" ;; ctrl-shift) echo "Ctrl+Shift" ;; caps) echo "Caps Lock" ;;
        ralt) echo "Right Alt" ;; menu) echo "Menu key" ;; esac
}
caps_label() {
    if [[ $KB_LAYOUT == *,* && $KB_SWITCH == caps ]]; then echo "switches layouts"; return; fi
    case $KB_CAPS in normal) echo "Caps Lock" ;; escape) echo "Escape" ;; ctrl) echo "Ctrl" ;; swap) echo "swapped with Escape" ;; esac
}
p_kbopts() {
    local errmsg="" cur="done"
    while true; do
        local items=("Variant|${KB_VARIANT:-default} · e.g. intl, dvorak, colemak|variant")
        [[ $KB_LAYOUT == *,* ]] && items+=("Switch layouts|$(switch_label)|switch")
        items+=("Caps Lock|$(caps_label)|caps" "Continue|keyboard: $(kb_summary)|done")
        screen "Hardware" "Keyboard options" "Layouts: $KB_LAYOUT. Enter changes an option."
        [[ -n $errmsg ]] && err_line "$errmsg"; errmsg=""
        nav_footer "enter" "change"
        menu 9 "$cur" "${items[@]}" || return 2
        cur=$ANSWER
        case $ANSWER in
            done) return 0 ;;
            variant)
                screen "Hardware" "Layout variant" "One per layout, comma separated (intl, or dvorak,). Empty: the default."
                footer "enter" "save" "$BKSP_KEY" "back (when empty)" "esc" "quit"
                if text_input 9 "$KB_VARIANT" "default"; then
                    if [[ $ANSWER =~ ^[a-z0-9_]*(,[a-z0-9_]*)*$ ]]; then KB_VARIANT=$ANSWER
                    else errmsg="'$ANSWER' doesn't look like an xkb variant."; fi
                fi ;;
            switch)
                screen "Hardware" "Switch layouts with" "Super+Space is taken by Noctalia's launcher."
                nav_footer "enter" "select"
                menu 9 "$KB_SWITCH" \
                    "Alt+Shift|the common choice|alt-shift" \
                    "Ctrl+Shift|like Windows|ctrl-shift" \
                    "Caps Lock|Caps Lock then only switches|caps" \
                    "Right Alt|loses AltGr for special characters|ralt" \
                    "Menu key|the key next to Right Ctrl|menu" && KB_SWITCH=$ANSWER ;;
            caps)
                if [[ $KB_LAYOUT == *,* && $KB_SWITCH == caps ]]; then errmsg="Caps Lock switches layouts; pick another switch key first."; continue; fi
                screen "Hardware" "Caps Lock" "What the Caps Lock key does."
                nav_footer "enter" "select"
                menu 9 "$KB_CAPS" \
                    "Caps Lock|unchanged|normal" \
                    "Escape|handy in Vim and terminals|escape" \
                    "Ctrl|an easy-to-reach Control key|ctrl" \
                    "Swap with Escape|Caps is Escape, Escape is Caps|swap" && KB_CAPS=$ANSWER ;;
        esac
    done
}
p_display() {
    (( ${#OUTPUTS[@]} )) || return 3
    local row name w h r sc lines=() hz
    for row in "${OUTPUTS[@]}"; do
        IFS='|' read -r name w h r sc <<< "$row"
        hz=""; (( r > 0 )) && hz=" @ $(( (r + 500) / 1000 )) Hz"
        lines+=("${X}${B}$(printf '%-10s' "$name")${R}${X}${w}x${h}${hz}${R}   ${D}suggested scale${R} ${P}${sc}x${R}")
    done
    screen "Hardware" "Displays" "Native resolution at the highest refresh rate. Pick the scale."
    card 9 "${lines[@]}"
    nav_footer "enter" "select"
    menu $(( 12 + ${#OUTPUTS[@]} )) "$SCALE" \
        "Suggested|each display as shown above|auto" \
        "100%|1x · small text, most space|1" \
        "125%|1.25x|1.25" \
        "150%|1.5x|1.5" \
        "175%|1.75x|1.75" \
        "200%|2x · large text|2" \
        "Leave it|don't touch display settings|none" || return 2
    SCALE=$ANSWER
}
p_keyboard() {
    local errmsg=""
    while true; do
        screen "Hardware" "Keyboard layout" "xkb layouts, comma separated; add one to switch to. e.g. us  de  us,ru"
        [[ -n $errmsg ]] && err_line "$errmsg"
        footer "enter" "continue" "$BKSP_KEY" "back (when empty)" "esc" "quit"
        text_input 9 "$KB_LAYOUT" "us" || return 2
        if [[ $ANSWER =~ ^[a-z]{2,}(,[a-z]{2,})*$ ]]; then KB_LAYOUT=$ANSWER; return 0; fi
        errmsg="'$ANSWER' doesn't look like an xkb layout list."
    done
}

p_dm() {
    [[ $INSTALL_GREETER -eq 1 && -n $CURRENT_DM ]] || { SWITCH_DM=1; return 3; }
    screen "Review" "Replace $CURRENT_DM?" "Two login managers can't run together."
    card 9 \
        "${X}${CURRENT_DM}${R} ${D}is your current login manager. Replacing it disables${R}" \
        "${D}it and enables greetd with Noctalia Greeter after the next reboot.${R}" \
        "${D}Your current session keeps running.${R}"
    nav_footer "enter" "select"
    menu 15 "$([[ $SWITCH_DM -eq 1 ]] && echo yes || echo no)" \
        "Replace it|use Noctalia Greeter|yes" \
        "Keep $CURRENT_DM|the greeter is installed but not enabled|no" || return 2
    [[ $ANSWER == yes ]] && SWITCH_DM=1 || SWITCH_DM=0
}

p_review() {
    [[ $AUR_HELPER == auto ]] && AUR_HELPER="$(default_helper)"
    fm_resolve
    screen "Review" "Ready to install" "Check your choices. Nothing has changed yet."
    local user_txt="$TARGET_USER" apps_txt="$TERM_APP" greeter_txt desk_txt aur_txt
    [[ $CREATE_USER -eq 1 ]] && user_txt="$TARGET_USER ${D}(new, sudo)${R}"
    if [[ $INSTALL_APPS -eq 1 ]]; then
        local bname="none"; [[ $BROWSER_APP != none ]] && bname="$(browser_field "$BROWSER_APP" 2)"
        local fname="none"; [[ $FM_APP != none ]] && fname="$(fm_field "$FM_APP" 2)"
        apps_txt="$TERM_APP, $fname, $bname"
    fi
    if [[ $INSTALL_GREETER -eq 0 ]]; then greeter_txt="${D}off${R}"
    elif [[ -n $CURRENT_DM && $SWITCH_DM -eq 0 ]]; then greeter_txt="installed ${D}(keeps $CURRENT_DM)${R}"
    elif [[ -n $CURRENT_DM ]]; then greeter_txt="Noctalia Greeter ${D}(replaces $CURRENT_DM)${R}"
    else greeter_txt="Noctalia Greeter"; fi
    desk_txt="$(comp_names)"
    if (( ${#desk_txt} > 50 )); then desk_txt="$(comp_field "${COMPS[0]}" 2), $(comp_field "${COMPS[1]}" 2) ${D}+$(( ${#COMPS[@]} - 2 )) more${R}"; fi
    case $AUR_HELPER in
        none) aur_txt="${D}none${R}" ;;
        "$EXISTING_HELPER") aur_txt="$AUR_HELPER ${D}(already installed)${R}" ;;
        *) aur_txt="$AUR_HELPER ${D}(will be installed)${R}" ;;
    esac
    local row4_label="AUR helper  " row4_txt=$aur_txt
    [[ $FAMILY != arch ]] && { row4_label="System      "; row4_txt="$FAMILY_LABEL"; }
    local core_txt
    if [[ $CONFIGS_ONLY -eq 1 ]]; then core_txt="configs only ${D}(install packages yourself)${R}"
    elif [[ $FAMILY == arch ]]; then core_txt="noctalia, portals, pipewire, fonts ${D}+ pacman -Syu${R}"
    else core_txt="noctalia, portals, pipewire, fonts ${D}(${FAMILY_LABEL})${R}"; fi
    local yes_chip="${T}${SYM_DONE} on${R}" off="${D}${SYM_TODO} off${R}" tl pa ll
    [[ $TYPE_TO_LAUNCH -eq 1 ]] && tl=$yes_chip || tl=$off
    [[ $POLKIT_AGENT -eq 1 ]] && pa=$yes_chip || pa=$off
    [[ $LID_FIX -eq 1 ]] && ll=$yes_chip || ll=$off
    local bp; [[ $BAR_PRESET -eq 1 ]] && bp=$yes_chip || bp=$off
    local sys_txt="${D}services${R} " nv
    if [[ $SERVICES_DISTRO -eq 0 ]]; then sys_txt+="${D}n/a${R}"
    elif [[ $SERVICES -eq 1 ]]; then sys_txt+=$yes_chip; else sys_txt+=$off; fi
    if [[ $NVIDIA_DRIVER -eq 1 && $CONFIGS_ONLY -eq 0 ]]; then
        [[ $NVIDIA_FIX -eq 1 ]] && nv=$yes_chip || nv=$off
        sys_txt+="  ${D}NVIDIA tweaks${R} ${nv}"
    fi
    local wp_txt="${D}default wallpaper${R}"; [[ $WALLPAPERS_ON -eq 1 ]] && wp_txt="${WALLPAPER^}"
    local ck="${T}${SYM_DONE}${R}" cx="${D}${SYM_TODO}${R}" a fo di fl look_txt
    [[ $DARK_APPS -eq 1 ]] && a=$ck || a=$cx
    [[ $FONTS -eq 1 ]] && fo=$ck || fo=$cx
    [[ $USER_DIRS -eq 1 ]] && di=$ck || di=$cx
    [[ $FLATHUB -eq 1 ]] && fl=$ck || fl=$cx
    look_txt="$(theme_field "$COLOR_THEME" 3) ${D}·${R} $wp_txt  ${D}apps${R} $a ${D}fonts${R} $fo ${D}dirs${R} $di ${D}flathub${R} $fl"
    local hw_txt; hw_txt="$(kb_summary)"
    outputs_on && hw_txt+=" ${D}· displays${R} $(display_summary)"
    card 8 \
        "${D}User        ${R}${X}${user_txt}${R}" \
        "${D}Desktop     ${R}${X}${desk_txt}${R}" \
        "${D}Core        ${R}${X}${core_txt}${R}" \
        "${D}${row4_label}${R}${X}${row4_txt}${R}" \
        "${D}Apps        ${R}${X}${apps_txt}${R}" \
        "${D}Hardware    ${R}${X}${hw_txt}${R}" \
        "${D}Look        ${R}${X}${look_txt}${R}" \
        "${D}Login       ${R}${X}${greeter_txt}${R}" \
        "${D}Extras      ${R}${D}bar${R} ${bp}  ${D}type-to-launch${R} ${tl}  ${D}polkit${R} ${pa}  ${D}lid${R} ${ll}" \
        "${D}System      ${R}${sys_txt}"
    nav_footer "enter" "select"
    local go="Install now|start the installation|install"
    [[ $DRY_RUN -eq 1 ]] && go="Show the plan|dry run: list what would change, change nothing|install"
    menu 20 install \
        "$go" \
        "Change my choices|back to the compositor list|change" \
        "Quit|leave without changing anything|quit" || return 2
    case $ANSWER in
        install) return 0 ;;
        change)  return 4 ;;
        *)       cancelled ;;
    esac
}

# Wizard: Backspace walks back through the pages, skipping hidden ones.
PAGES=(p_welcome p_user p_newname p_newpass p_desktop p_extras p_wallpaper p_theme p_look p_aur p_term p_fm p_browser p_keyboard p_kbopts p_display p_dm p_review)
tui_decisions() {
    if [[ $IS_ROOT -eq 1 && -n $TARGET_USER ]]; then
        if id "$TARGET_USER" &>/dev/null; then USER_PRESET=1; else CREATE_USER=1; fi
    fi
    [[ $IS_ROOT -eq 0 ]] && TARGET_USER="$(id -un)"
    # Start the compositor list unticked, so Enter picks the highlighted one.
    [[ $COMPS_FROM_FLAG -eq 0 ]] && COMPS=()
    local i=0 dir=1 rc desktop_i=0 j
    for j in "${!PAGES[@]}"; do [[ ${PAGES[j]} == p_desktop ]] && desktop_i=$j; done
    while (( i < ${#PAGES[@]} )); do
        if "${PAGES[i]}"; then rc=0; else rc=$?; fi
        case $rc in
            0) dir=1; i=$(( i + 1 )) ;;
            2) dir=-1; i=$(( i - 1 )) ;;
            3) i=$(( i + dir )) ;;
            4) dir=1; i=$desktop_i ;;
        esac
        (( i < 0 )) && { i=0; dir=1; }
    done
    return 0   # the loop's last test is usually false; don't let set -e see that
}

plain_decisions() {
    if [[ $IS_ROOT -eq 1 ]]; then
        local users; mapfile -t users < <(existing_users)
        if [[ -z $TARGET_USER ]]; then
            (( ${#users[@]} == 1 )) || die "Running as root: pass --user=NAME (existing users: ${users[*]:-none}). To create a user, use the TUI."
            TARGET_USER="${users[0]}"
        fi
        id "$TARGET_USER" &>/dev/null || die "User '$TARGET_USER' doesn't exist. Create it first or use the TUI."
    else
        TARGET_USER="$(id -un)"
    fi
    plain_ask() {  # plain_ask "question" default
        local q="$1" def="$2" reply
        [[ $ASSUME_YES -eq 1 ]] && { [[ $def == y ]]; return; }
        [[ $def == y ]] && q+=" [Y/n] " || q+=" [y/N] "
        read -r -p "$q" reply </dev/tty || reply=""
        [[ ${reply:-$def} =~ ^[Yy] ]]
    }
    [[ $GREETER_DISTRO -eq 1 && $CONFIGS_ONLY -eq 0 ]] || INSTALL_GREETER=0
    if [[ $INSTALL_GREETER -eq 1 ]]; then plain_ask "Install Noctalia Greeter (login screen) with greetd?" y || INSTALL_GREETER=0; fi
    if [[ $INSTALL_GREETER -eq 1 && -n $CURRENT_DM ]]; then plain_ask "Disable $CURRENT_DM and use greetd?" y || SWITCH_DM=0; fi
    if [[ $IS_LAPTOP -eq 1 && $LID_FIX -eq 0 ]] && lid_supported; then plain_ask "Laptop detected. Lock before suspend on lid close?" n && LID_FIX=1; fi
    lid_supported || LID_FIX=0
    [[ $HAS_SYSTEMD -eq 1 && $CONFIGS_ONLY -eq 0 ]] || LID_FIX=0
    [[ $GREETER_DISTRO -eq 1 && $CONFIGS_ONLY -eq 0 ]] || INSTALL_GREETER=0
    for c in "${COMPS[@]}"; do
        [[ ${COMP_OK[$c]:-1} -eq 1 ]] || die "$(comp_field "$c" 2) can't be installed here: ${COMP_WHY[$c]}."
    done
    [[ $AUR_HELPER == auto ]] && AUR_HELPER="$(default_helper)"
    fm_resolve
    if [[ $INSTALL_APPS -eq 1 && $FM_APP != none && $CONFIGS_ONLY -eq 0 ]]; then
        fm_scan
        [[ -n ${FM_PKG[$FM_APP]} ]] || die "$(fm_field "$FM_APP" 2) isn't in your repositories on $FAMILY_LABEL; pick another --file-manager."
    fi
    if [[ $AUR_HELPER == none ]] && needs_aur; then die "$(aur_comp_names) is only in the AUR: use --aur-helper=paru or yay."; fi
    info "Compositors: $(comp_names) | AUR helper: $AUR_HELPER"
    info "User: $TARGET_USER | apps: $([[ $INSTALL_APPS -eq 1 ]] && echo "$TERM_APP $FM_APP $BROWSER_APP" || echo "$TERM_APP") | layout: $KB_LAYOUT"
    info "Theme: $(theme_field "$COLOR_THEME" 3) | app theme: $([[ $DARK_APPS -eq 1 ]] && echo on || echo off) | fonts: $([[ $FONTS -eq 1 ]] && echo on || echo off) | keyboard: $(kb_summary)"
    if outputs_on; then info "Displays: $(display_summary)"; fi
    [[ $SERVICES_DISTRO -eq 1 ]] && info "Desktop services: $([[ $SERVICES -eq 1 ]] && echo on || echo off)$([[ $NVIDIA_FIX -eq 1 ]] && echo " | NVIDIA tweaks: on")"
    [[ $DRY_RUN -eq 1 ]] && return 0
    if [[ $CONFIGS_ONLY -eq 1 ]]; then
        info "Configs only on $FAMILY_LABEL: $FAMILY_NOTE"
        plain_ask "Write the configs now?" y || die "Aborted."
    else
        plain_ask "Continue with installation on $FAMILY_LABEL?" y || die "Aborted."
    fi
}

# =====================================================================
#  Install steps
# =====================================================================
# Step list for the install screen (id|label), built from the choices.
INSTALL_STEPS=()
# Packages for the current choices -> PK_ESSENTIAL, PK_OPTIONAL, PK_BACKPORTS.
# Essential ones must exist; optional ones are skipped when missing.
collect_packages() {
    PK_ESSENTIAL=(); PK_OPTIONAL=(); PK_BACKPORTS=()
    local c g p cp line
    addp() { local -n _arr=$1; local _t=(); read -ra _t <<< "$2"; _arr+=("${_t[@]}"); }   # addp ARRAY "pkg pkg"
    addp PK_ESSENTIAL "$(pkgs noctalia)"
    for c in "${COMPS[@]}"; do
        cp="$(comp_repo_pkgs "$c")"
        [[ -z $cp ]] && continue
        PK_ESSENTIAL+=("${cp%% *}")
        [[ $cp == *" "* ]] && addp PK_OPTIONAL "${cp#* }"
    done
    for g in portal-gtk keyring audio media fonts; do addp PK_OPTIONAL "$(pkgs "$g")"; done
    addp PK_ESSENTIAL "$(pkgs "$TERM_APP")"   # always: Mod+Return is your way in
    fm_resolve
    if [[ $INSTALL_APPS -eq 1 && $FM_APP != none ]]; then
        fm_scan; [[ -n ${FM_PKG[$FM_APP]} ]] && PK_OPTIONAL+=("${FM_PKG[$FM_APP]}")
        # Luciole's trash and remote folders (GVfs), "open terminal here", video thumbnails
        if luciole_wanted; then PK_OPTIONAL+=(gvfs xdg-terminal-exec ffmpegthumbnailer); fi
    fi
    [[ $INSTALL_GREETER -eq 1 ]] && addp PK_ESSENTIAL "$(pkgs greeter)"
    if [[ $INSTALL_GREETER -eq 1 || $POLKIT_AGENT -eq 1 ]]; then addp PK_OPTIONAL "$(pkgs polkit)"; fi
    if [[ $AUR_HELPER != none ]]; then PK_OPTIONAL+=(base-devel git); [[ $IS_ROOT -eq 1 ]] && PK_OPTIONAL+=(sudo); fi
    while IFS=$'\t' read -r _ line; do addp PK_OPTIONAL "$line"; done < <(service_plan)
    if [[ $DARK_APPS -eq 1 ]]; then for g in gtk-theme icons cursor dconf qtct; do addp PK_OPTIONAL "$(pkgs "$g")"; done; fi
    if [[ $FONTS -eq 1 ]]; then for g in ui-font nerd-font xz; do addp PK_OPTIONAL "$(pkgs "$g")"; done; fi
    [[ $USER_DIRS -eq 1 ]] && addp PK_OPTIONAL "$(pkgs user-dirs)"
    [[ $FLATHUB -eq 1 ]] && addp PK_OPTIONAL "$(pkgs flatpak)"
    [[ $AVATAR -eq 1 ]] && addp PK_OPTIONAL "$(pkgs accounts)"
    has_comp labwc && outputs_on && addp PK_OPTIONAL "$(pkgs wlr-randr)"

    # Debian trixie: the greeter and Umbriel come from trixie-backports.
    if [[ $FAMILY == debian && $DEB_SUITE == trixie ]]; then
        local keep=()
        for p in "${PK_ESSENTIAL[@]}"; do
            case $p in noctalia-greeter|umbriel|xdg-desktop-portal-umbriel) PK_BACKPORTS+=("$p") ;; *) keep+=("$p") ;; esac
        done
        PK_ESSENTIAL=("${keep[@]}")
        for p in "${PK_OPTIONAL[@]}"; do [[ $p == xdg-desktop-portal-umbriel ]] && PK_BACKPORTS+=("$p"); done
    fi
    # The same package can come from two choices (Arch's fonts and the Nerd Font).
    mapfile -t PK_ESSENTIAL < <(printf '%s\n' "${PK_ESSENTIAL[@]}" | awk 'NF && !seen[$0]++')
    mapfile -t PK_OPTIONAL < <(printf '%s\n' "${PK_OPTIONAL[@]}" | awk -v ess=" ${PK_ESSENTIAL[*]} " 'NF && !seen[$0]++ && index(ess, " " $0 " ") == 0')
    true
}

# Services worth enabling: prints "UNIT<TAB>packages" lines. Skips anything
# already enabled and anything that would fight another tool.
service_plan() {
    [[ $SERVICES -eq 1 ]] || return 0
    local u net=1
    for u in NetworkManager systemd-networkd connman netctl wicked; do unit_enabled "$u.service" && net=0; done
    [[ $net -eq 1 ]] && printf 'NetworkManager.service\t%s\n' "$(pkgs networkmanager)"
    if [[ $HAS_BT -eq 1 ]] && ! unit_enabled bluetooth.service; then
        printf 'bluetooth.service\t%s\n' "$(pkgs bluetooth)"
    fi
    if [[ $IS_LAPTOP -eq 1 ]]; then
        local power=1
        for u in power-profiles-daemon tuned tuned-ppd tlp auto-cpufreq; do unit_enabled "$u.service" && power=0; done
        [[ $power -eq 1 ]] && printf 'power-profiles-daemon.service\t%s\n' "$(pkgs power)"
    fi
    true
}

# NVIDIA tweaks: prints "FILE<TAB>what it does" for each file it would write.
NV_MODESET_FILE=/etc/modprobe.d/90-noctalia-nvidia.conf
NV_PROFILE_FILE=/etc/nvidia/nvidia-application-profiles-rc.d/50-noctalia-niri-vram.json
nvidia_plan() {
    [[ $NVIDIA_FIX -eq 1 ]] || return 0
    if [[ $(cat /sys/module/nvidia_drm/parameters/modeset 2>/dev/null) != Y ]]; then
        printf '%s\t%s\n' "$NV_MODESET_FILE" "turn on NVIDIA kernel modesetting (Wayland needs it)"
    fi
    if has_comp niri && ! grep -rqs GLVidHeapReuseRatio /etc/nvidia/nvidia-application-profiles-rc.d/; then
        printf '%s\t%s\n' "$NV_PROFILE_FILE" "stop niri holding on to video memory (niri's NVIDIA fix)"
    fi
    true
}
apply_nvidia() {
    local f what
    while IFS=$'\t' read -r f what; do
        as_root mkdir -p "$(dirname "$f")"
        case $f in
            "$NV_MODESET_FILE")
                printf '# Written by noctalia-installer: Wayland compositors need modesetting\noptions nvidia_drm modeset=1\n' \
                    | as_root tee "$f" >/dev/null
                warn "NVIDIA modesetting turned on. Rebuild your initramfs (e.g. sudo mkinitcpio -P, sudo dracut -f or sudo update-initramfs -u) and reboot." ;;
            "$NV_PROFILE_FILE")
                cat <<'JSON' | as_root tee "$f" >/dev/null
{
    "rules": [
        {
            "pattern": { "feature": "procname", "matches": "niri" },
            "profile": "Limit Free Buffer Pool On Wayland Compositors"
        }
    ],
    "profiles": [
        {
            "name": "Limit Free Buffer Pool On Wayland Compositors",
            "settings": [ { "key": "GLVidHeapReuseRatio", "value": 0 } ]
        }
    ]
}
JSON
                ;;
        esac
        rec sysfile "$f"
        ok "NVIDIA: $what ($f)"
    done < <(nvidia_plan)
}

build_install_steps() {
    INSTALL_STEPS=()
    [[ $CREATE_USER -eq 1 ]] && INSTALL_STEPS+=("user|Create user $TARGET_USER")
    if [[ $CONFIGS_ONLY -eq 0 ]]; then
        [[ $FAMILY != arch ]] && INSTALL_STEPS+=("repos|Add the Noctalia repository")
        INSTALL_STEPS+=("pkgs|Install packages")
    fi
    [[ $AUR_HELPER != none && $AUR_HELPER != "$EXISTING_HELPER" ]] && INSTALL_STEPS+=("helper|Install $AUR_HELPER")
    needs_aur && INSTALL_STEPS+=("aur|Build $(aur_comp_names) from the AUR")
    if [[ $INSTALL_APPS -eq 1 && $BROWSER_APP != none && $CONFIGS_ONLY -eq 0 ]]; then
        INSTALL_STEPS+=("browser|Install $(browser_field "$BROWSER_APP" 2) ($(browser_source "$BROWSER_APP"))")
    fi
    INSTALL_STEPS+=("files|Write $(comp_names | cut -c1-40) config" "check|Validate configs")
    [[ $LID_FIX -eq 1 ]] && INSTALL_STEPS+=("lid|Configure lid close")
    if [[ $INSTALL_GREETER -eq 1 ]]; then INSTALL_STEPS+=("greeter|Set up Noctalia Greeter" "dm|Enable the login screen"); fi
    INSTALL_STEPS+=("look|Theme apps, fonts and folders")
    [[ $DT_WALLS -eq 1 ]] && INSTALL_STEPS+=("dtwalls|Download DT's wallpapers")
    [[ $FLATHUB -eq 1 ]] && INSTALL_STEPS+=("flathub|Add Flathub")
    [[ $SERVICES -eq 1 ]] && INSTALL_STEPS+=("services|Enable desktop services")
    [[ $NVIDIA_FIX -eq 1 ]] && INSTALL_STEPS+=("nvidia|Apply NVIDIA tweaks")
    return 0
}

# ---------- colour theme, app theme, fonts, folders, Flathub ----------
# Noctalia's built-in templates recolour the compositors, GTK, Qt and the
# terminal whenever the theme (or, with "wallpaper", the wallpaper) changes.
theme_template_ids() {
    local ids=() c
    for c in "${COMPS[@]}"; do
        case $c in niri|hyprland|sway|scroll|labwc|umbriel) ids+=("$c") ;;
            mango) mango_is_legacy || ids+=(mango) ;; kde) ids+=(kcolorscheme) ;; esac
    done
    [[ $DARK_APPS -eq 1 ]] && ids+=(gtk3 gtk4 qt)
    case $TERM_APP in alacritty|kitty|foot|ghostty|wezterm) ids+=("$TERM_APP") ;; esac
    [[ $INSTALL_APPS -eq 1 && $FM_APP == luciole ]] && ids+=(luciole)
    local out="" i; for i in "${ids[@]}"; do out+="\"$i\", "; done
    echo "[${out%, }]"
}
write_theme_toml() {  # write_theme_toml FILE
    {
        echo "# Written by noctalia-installer/install.sh"
        echo "[theme]"
        echo 'mode = "dark"'
        if [[ $COLOR_THEME == wallpaper ]]; then echo 'source = "wallpaper"'
        else echo 'source = "builtin"'; echo "builtin = \"$(theme_field "$COLOR_THEME" 2)\""; fi
        echo
        echo "[theme.templates]"
        echo "enable_builtin_templates = true"
        echo "builtin_ids = $(theme_template_ids)"
    } > "$1"
}

GREETER_STATE=/var/lib/noctalia-greeter
# The login screen starts in the installer's colour theme and wallpaper. Noctalia
# then re-syncs it (auto_sync) whenever the theme, wallpaper or font changes.
greeter_match_theme() {  # greeter_match_theme GREETER_USER
    local g=$1 gg dir=$GREETER_STATE scheme wall="" cur bak tmp="$TMP_DIR/greeter-sync.toml"
    gg="$(id -gn "$g")"
    if ! as_root test -d "$dir"; then
        warn "No $dir yet; the login screen keeps its default look until you sync it from Noctalia."
        return 0
    fi
    # Same palette names as Noctalia's. Wallpaper colours arrive with the first sync.
    scheme="$(theme_field "$COLOR_THEME" 2)"; [[ -n $scheme ]] || scheme=Noctalia
    if [[ $WALLPAPERS_ON -eq 1 && -f $TMP_DIR/noctalia-$WALLPAPER.jpg ]]; then
        wall="$dir/wallpaper-installer.jpg"
        as_root test -e "$wall" || rec sysfile "$wall"
        as_root install -m 0644 -o "$g" -g "$gg" "$TMP_DIR/noctalia-$WALLPAPER.jpg" "$wall"
    fi
    cur="$dir/sync.toml"
    if as_root test -f "$cur"; then
        bak="$cur.bak.$(date +%Y%m%d-%H%M%S)"; as_root cp -p "$cur" "$bak"
        rec sysrestore "$cur" "$bak"
        as_root cat "$cur" > "$tmp.in"
    else
        rec sysrestore "$cur" -
        : > "$tmp.in"
    fi
    # sync.toml is the greeter's own lower-priority state: picking another scheme on
    # the login screen, or a sync from Noctalia, still overrides this.
    awk -v scheme="$scheme" -v wall="$wall" '
        /^[[:space:]]*\[/ {
            sec = $0; gsub(/[[:space:]]/, "", sec)
            skip = (wall != "" && sec == "[appearance.wallpaper]")
            if (sec == "[appearance]") { print; print "scheme = \"" scheme "\""; had = 1; next }
        }
        skip { next }
        sec == "[appearance]" && /^[[:space:]]*scheme[[:space:]]*=/ { next }
        { print }
        END {
            if (!had) printf "\n[appearance]\nscheme = \"%s\"\n", scheme
            if (wall != "") printf "\n[appearance.wallpaper]\npath = \"%s\"\nfill_mode = \"crop\"\n", wall
        }' "$tmp.in" > "$tmp"
    as_root install -m 0644 -o "$g" -g "$gg" "$tmp" "$cur"
    if [[ $COLOR_THEME == wallpaper ]]; then ok "Noctalia Greeter gets your wallpaper's colours at the first login"
    else ok "Noctalia Greeter uses the $(theme_field "$COLOR_THEME" 3) theme$([[ -n $wall ]] && echo " and the ${WALLPAPER^} wallpaper")"; fi

    # Keep it in step later without a password prompt each time. The rule only covers
    # the greeter's appearance sync (Noctalia Greeter 1.5 and newer).
    if command -v noctalia-greeter >/dev/null \
        && as_root noctalia-greeter passwordless-sync enable "$TARGET_USER" >>"$LOG" 2>&1; then
        rec greeter_sync "$TARGET_USER"
        local t="$NOCTALIA_DIR/10-installer.toml"
        if [[ -f $t ]] && ! grep -q '^\[shell\.greeter_sync\]' "$t"; then
            printf '\n[shell.greeter_sync]\nauto_sync = true\n' | as_user tee -a "$t" >/dev/null
        fi
        ok "Noctalia keeps the login screen in step with your theme and wallpaper"
    else
        warn "This greeter can't sync without a password; after changing the theme use Settings → Lock Screen → Sync Greeter."
    fi
}

user_gsettings() {  # user_gsettings KEY VALUE — org.gnome.desktop.interface, recorded for --uninstall
    command -v gsettings >/dev/null && command -v dbus-run-session >/dev/null || return 0
    local old
    old="$(as_user dbus-run-session -- gsettings get org.gnome.desktop.interface "$1" 2>/dev/null)" || return 0
    as_user dbus-run-session -- gsettings set org.gnome.desktop.interface "$1" "$2" 2>/dev/null || return 0
    rec gsetting "$1" "$old"
}
fetch_into() {  # fetch_into URL DIR — download a .tar.xz release into DIR (as the user)
    local tmp="$TMP_DIR/fetch.tar.xz"
    curl -fsSL --retry 2 -o "$tmp" "$1" 2>>"$LOG" || return 1
    mk_user_dir "$(dirname "$2")" "$2"
    tar -xJf "$tmp" -C "$2" || return 1
    [[ $IS_ROOT -eq 1 ]] && chown -R "$TARGET_USER:$TARGET_GROUP" "$2"
    true
}
theme_dirs_exist() { local d; for d in /usr/share/themes "$TARGET_HOME/.local/share/themes" "$TARGET_HOME/.themes"; do [[ -d $d/$1 ]] && return 0; done; return 1; }

# The terminal (and Luciole) get a slightly see-through background of their
# own, so the compositor's blur shows behind them while text stays sharp.
# Only for a config that doesn't exist yet: yours is never edited. Noctalia's
# colour templates then add their include to it.
see_through_apps() {
    [[ $SEE_THROUGH -eq 1 ]] || return 0
    if ! blur_comp; then
        ok "Terminal and file manager stay opaque: Sway, Scroll and Labwc don't blur behind windows"; return 0
    fi
    local dest body name
    case $TERM_APP in
        alacritty) dest=alacritty/alacritty.toml; body=$'[window]\nopacity = 0.85\nblur = true' ;;
        kitty)     dest=kitty/kitty.conf;         body=$'background_opacity 0.85\nbackground_blur 1' ;;
        foot)      dest=foot/foot.ini;            body=$'[colors-dark]\nalpha=0.85' ;;
        ghostty)   dest=ghostty/config;           body=$'background-opacity = 0.85\nbackground-blur = true' ;;
        wezterm)   dest=wezterm/wezterm.lua
                   body=$'local wezterm = require("wezterm")\nlocal config = wezterm.config_builder()\n\nconfig.window_background_opacity = 0.85\n\nreturn config' ;;
        *) dest="" ;;
    esac
    see_through_file "$dest" "$body" "$TERM_APP"
    if [[ $INSTALL_APPS -eq 1 && $FM_APP == luciole ]]; then
        see_through_file luciole/config.toml $'schema_version = 1\n\n[browser]\nbackground_opacity = 0.85' Luciole
    fi
}
see_through_file() {  # see_through_file PATH_IN_CONFIG BODY NAME
    [[ -n $1 ]] || return 0
    local f="$CONFIG_HOME/$1" c="#"; [[ $1 == *.lua ]] && c="--"
    if [[ -s $f ]]; then ok "Kept your $3 config ($f); set its background opacity yourself for blur behind it"; return 0; fi
    printf '%s Written by noctalia-installer: a see-through background so the blur behind shows.\n%s\n' "$c" "$2" > "$TMP_DIR/see-through"
    place_user_file "$TMP_DIR/see-through" "$f"
}

apply_look() {
    local data="$TARGET_HOME/.local/share"
    mk_user_dir "$TARGET_HOME/.local" "$data"
    if [[ $FONTS -eq 1 ]]; then
        if ! grep -qi "JetBrainsMono Nerd" < <(fc-list 2>/dev/null); then
            local fdir="$data/fonts/JetBrainsMonoNerd"
            mk_user_dir "$data/fonts"
            if fetch_into "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz" "$fdir"; then
                rec userdir "$fdir"; ok "Installed JetBrains Mono Nerd Font in $fdir"
            else warn "Couldn't download JetBrains Mono Nerd Font; Noctalia's icons still work, the terminal uses your default monospace font."; fi
        fi
        # Inter for the interface, the Nerd Font for monospace (terminals ask for "monospace").
        mk_user_dir "$CONFIG_HOME/fontconfig" "$CONFIG_HOME/fontconfig/conf.d"
        cat > "$TMP_DIR/60-noctalia-fonts.conf" <<'XML'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<!-- Written by noctalia-installer: Inter for sans-serif, JetBrains Mono Nerd Font for monospace -->
<fontconfig>
  <alias><family>sans-serif</family><prefer><family>Inter</family></prefer></alias>
  <alias><family>monospace</family><prefer><family>JetBrainsMono Nerd Font</family><family>JetBrains Mono</family></prefer></alias>
</fontconfig>
XML
        place_user_file "$TMP_DIR/60-noctalia-fonts.conf" "$CONFIG_HOME/fontconfig/conf.d/60-noctalia-fonts.conf"
        as_user fc-cache -f >/dev/null 2>&1 || true
    fi

    if [[ $DARK_APPS -eq 1 ]]; then
        if ! theme_dirs_exist adw-gtk3-dark; then   # not packaged here: take the upstream release
            local url
            url="$(curl -fsSL https://api.github.com/repos/lassekongo83/adw-gtk3/releases/latest 2>>"$LOG" \
                | grep -o '"browser_download_url": *"[^"]*\.tar\.xz"' | head -n1 | cut -d'"' -f4)" || url=""
            if [[ -n $url ]] && fetch_into "$url" "$data/themes"; then
                rec userdir "$data/themes/adw-gtk3"; rec userdir "$data/themes/adw-gtk3-dark"
                ok "Installed the adw-gtk3 theme in $data/themes"
            else warn "Couldn't get the adw-gtk3 theme; GTK 3 apps use Adwaita dark instead."; fi
        fi
        local icons=Papirus-Dark font="Inter 11"
        [[ -d /usr/share/icons/Papirus-Dark ]] || icons=Adwaita
        grep -qi '\bInter\b' < <(fc-list 2>/dev/null) || font="Sans 11"
        user_gsettings color-scheme "'prefer-dark'"
        user_gsettings icon-theme "'$icons'"
        user_gsettings cursor-theme "'Adwaita'"
        user_gsettings cursor-size 24
        user_gsettings font-name "'$font'"
        theme_dirs_exist adw-gtk3-dark && user_gsettings gtk-theme "'adw-gtk3-dark'"
        # The same for apps that read GTK's settings.ini instead
        local g
        for g in gtk-3.0 gtk-4.0; do
            mk_user_dir "$CONFIG_HOME/$g"
            {
                echo "[Settings]"
                echo "gtk-application-prefer-dark-theme=1"
                [[ $g == gtk-3.0 ]] && { theme_dirs_exist adw-gtk3-dark && echo "gtk-theme-name=adw-gtk3-dark" || echo "gtk-theme-name=Adwaita-dark"; }
                echo "gtk-icon-theme-name=$icons"
                echo "gtk-cursor-theme-name=Adwaita"
                echo "gtk-cursor-theme-size=24"
                echo "gtk-font-name=$font"
            } > "$TMP_DIR/settings-$g.ini"
            place_user_file "$TMP_DIR/settings-$g.ini" "$CONFIG_HOME/$g/settings.ini"
        done
        # Xwayland apps find the cursor through the default icon theme
        mk_user_dir "$data/icons" "$data/icons/default"
        printf '[Icon Theme]\nInherits=Adwaita\n' > "$TMP_DIR/index.theme"
        place_user_file "$TMP_DIR/index.theme" "$data/icons/default/index.theme"
        # Qt: qt6ct with the colours Noctalia's "qt" template writes
        mk_user_dir "$CONFIG_HOME/qt6ct" "$CONFIG_HOME/qt6ct/colors"
        printf '[Appearance]\ncolor_scheme_path=%s\ncustom_palette=true\nicon_theme=%s\nstandard_dialogs=default\nstyle=Fusion\n' \
            "$CONFIG_HOME/qt6ct/colors/noctalia.conf" "$icons" > "$TMP_DIR/qt6ct.conf"
        place_user_file "$TMP_DIR/qt6ct.conf" "$CONFIG_HOME/qt6ct/qt6ct.conf"
        if [[ $FLATHUB -eq 1 ]] && command -v flatpak >/dev/null; then
            as_root flatpak install -y --noninteractive flathub org.gtk.Gtk3theme.adw-gtk3-dark >/dev/null 2>&1 || true
        fi
        ok "Apps: dark, $icons icons, Adwaita cursor; colours follow the theme"
    fi

    if [[ $USER_DIRS -eq 1 ]] && command -v xdg-user-dirs-update >/dev/null; then
        if as_user xdg-user-dirs-update; then ok "Created Documents, Downloads, Music, Pictures, Videos…"
        else warn "xdg-user-dirs-update couldn't create the standard folders; it runs again at your first login."; fi
    fi
    true
}

setup_flathub() {
    command -v flatpak >/dev/null || { warn "Flatpak isn't available here; skipped Flathub."; return 0; }
    if grep -q '^flathub' < <(flatpak remotes --system 2>/dev/null); then ok "Flathub is already set up"; return 0; fi
    if as_root flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo; then
        rec flathub added; ok "Flathub added: install apps with flatpak install flathub <app>"
    else warn "Couldn't add Flathub"; fi
}

# ---------- Luciole as the Open/Save file picker ----------
# xdg-desktop-portal reads the first <desktop>-portals.conf it finds, with no
# merging, so each per-desktop file starts from the system one (or the
# compositor's usual defaults) and only puts Luciole first for FileChooser.
# A listed backend that isn't running falls back to the next one.
portal_desktop() {  # XDG_CURRENT_DESKTOP name of a compositor ("" = leave alone)
    case $1 in niri|sway|scroll|mango|labwc) echo "$1" ;; hyprland) echo hyprland ;; *) echo "" ;; esac
}
portal_defaults() {
    case $1 in
        niri)     printf '[preferred]\ndefault=gnome;gtk;\norg.freedesktop.impl.portal.Access=gtk;\norg.freedesktop.impl.portal.Notification=gtk;\norg.freedesktop.impl.portal.Secret=gnome-keyring;\n' ;;
        hyprland) printf '[preferred]\ndefault=hyprland;gtk\n' ;;
        mango)    printf '[preferred]\ndefault=gtk\norg.freedesktop.impl.portal.ScreenCast=wlr\norg.freedesktop.impl.portal.Screenshot=wlr\norg.freedesktop.impl.portal.Inhibit=none\n' ;;
        labwc)    printf '[preferred]\ndefault=wlr;*\norg.freedesktop.impl.portal.Inhibit=none\n' ;;
        *)        printf '[preferred]\ndefault=wlr;gtk\n' ;;
    esac
}
luciole_portal() {
    [[ $INSTALL_APPS -eq 1 && $FM_APP == luciole ]] || return 0
    local c name src d dest base="$TMP_DIR/portals-base" out="$TMP_DIR/portals-out"
    for c in "${COMPS[@]}"; do
        name="$(portal_desktop "$c")"; [[ -n $name ]] || continue
        dest="$CONFIG_HOME/xdg-desktop-portal/$name-portals.conf"
        if [[ -f $dest ]]; then
            grep -q '^org\.freedesktop\.impl\.portal\.FileChooser=luciole' "$dest" && continue
            cp "$dest" "$base"
        else
            src=""
            for d in /etc/xdg-desktop-portal /usr/share/xdg-desktop-portal; do
                [[ -f $d/$name-portals.conf ]] && { src=$d/$name-portals.conf; break; }
            done
            if [[ -n $src ]]; then cp "$src" "$base"; else portal_defaults "$name" > "$base"; fi
        fi
        # FileChooser=luciole;<whatever was used before>
        awk '
            /^\[/ { insec = ($0 == "[preferred]") }
            insec && /^default=/ { def = substr($0, 9) }
            insec && /^org\.freedesktop\.impl\.portal\.FileChooser=/ { old = substr($0, index($0, "=") + 1); next }
            { lines[++n] = $0; if ($0 == "[preferred]") pref = n }
            END {
                prev = old != "" ? old : (def != "" ? def : "gtk")
                if (!pref) { lines[++n] = "[preferred]"; pref = n }
                for (i = 1; i <= n; i++) {
                    print lines[i]
                    if (i == pref) print "# Luciole first for Open/Save dialogs (noctalia-installer)\norg.freedesktop.impl.portal.FileChooser=luciole;" prev
                }
            }' "$base" > "$out"
        mk_user_dir "$CONFIG_HOME/xdg-desktop-portal"
        place_user_file "$out" "$dest"
    done
    ok "Luciole is the Open/Save file picker (from your next login)"
}

# ---------- profile picture: Noctalia's owl, unless you have one ----------
# Noctalia (and the greeter) show the AccountsService icon when
# [shell] avatar_path is empty, so that's where the owl goes; ~/.face too,
# for other apps. Without AccountsService, avatar_path points at ~/.face.
AVATAR_TOML=""
set_avatar() {
    AVATAR_TOML=""
    [[ $AVATAR -eq 1 ]] || return 0
    local src="$TMP_DIR/noctalia-avatar.png" face="$TARGET_HOME/.face"
    local adir=/var/lib/AccountsService ufile icon cur=""
    get_cfg avatar/noctalia.png "$src"
    ufile="$adir/users/$TARGET_USER"; icon="$adir/icons/$TARGET_USER"
    cur="$(as_root sed -n 's/^Icon=//p' "$ufile" 2>/dev/null | head -n1)" || cur=""
    # Keep a picture the user already has (one we put there before doesn't count).
    if [[ -n $cur ]] && as_root test -s "$cur" && ! as_root cmp -s "$cur" "$src"; then
        ok "Keeping your profile picture ($cur)"; return 0
    fi
    if [[ -s $face ]] && ! cmp -s "$face" "$src"; then
        ok "Keeping your profile picture (~/.face)"; return 0
    fi
    place_user_file "$src" "$face"
    if [[ -d $adir ]] && as_root mkdir -p "$adir/icons" "$adir/users" 2>/dev/null; then
        as_root test -e "$icon" || rec sysfile "$icon"
        as_root install -m 644 "$src" "$icon"
        local ubak="-"
        if as_root test -f "$ufile"; then
            ubak="$ufile.bak.$(date +%Y%m%d-%H%M%S)"; as_root cp -p "$ufile" "$ubak"
        fi
        rec sysrestore "$ufile" "$ubak"
        {
            if as_root test -f "$ufile"; then as_root grep -v '^Icon=' "$ufile"; else echo "[User]"; fi
        } | awk -v icon="Icon=$icon" '{ print } $0 == "[User]" && !done { print icon; done = 1 } END { if (!done) { print "[User]"; print icon } }' \
            > "$TMP_DIR/accounts-user"
        as_root install -m 600 "$TMP_DIR/accounts-user" "$ufile"
        ok "Profile picture: Noctalia's owl (shows in Noctalia and on the login screen after a reboot)"
    else
        # shellcheck disable=SC2088  # written literally into the TOML; Noctalia expands it
        AVATAR_TOML="~/.face"
        ok "Profile picture: Noctalia's owl (~/.face)"
    fi
}

# ---------- extra wallpapers: Derek Taylor's collection ----------
# Downloaded from its GitLab repository at install time (not shipped
# here). The images belong to their creators; DT collected them.
DT_WALLS_URL="https://gitlab.com/dwt1/wallpapers/-/archive/master/wallpapers-master.tar.gz"
dt_walls_dir() { echo "$TARGET_HOME/Pictures/Wallpapers/dt-wallpapers"; }
install_dt_walls() {
    local dir tmp="$TMP_DIR/dt-walls.tar.gz" n
    dir="$(dt_walls_dir)"
    if ! curl -fL --retry 2 -o "$tmp" "$DT_WALLS_URL" 2>>"$LOG"; then
        warn "Couldn't download DT's wallpapers from gitlab.com; get them later from https://gitlab.com/dwt1/wallpapers"
        return 0
    fi
    mk_user_dir "$TARGET_HOME/Pictures" "$TARGET_HOME/Pictures/Wallpapers"
    [[ -e $dir ]] || rec userdir "$dir"
    mkdir -p "$dir"
    if ! tar -xzf "$tmp" -C "$dir" --strip-components=1 2>>"$LOG"; then
        warn "DT's wallpaper download was incomplete; get them later from https://gitlab.com/dwt1/wallpapers"
        return 0
    fi
    # Keep only the images: no README, licence or repo files
    find "$dir" -type f ! \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) -delete
    find "$dir" -mindepth 1 -type d -empty -delete
    [[ $IS_ROOT -eq 1 ]] && chown -R "$TARGET_USER:$TARGET_GROUP" "$dir"
    rm -f "$tmp"
    n="$(find "$dir" -type f | wc -l)"
    ok "Added $n wallpapers from DT's collection to $dir"
}

# ---------- --dry-run: show the plan, change nothing ----------
planned_files() {  # every file the install would write, one per line
    local c
    for c in "${COMPS[@]}"; do
        case $c in
            niri)     echo "$CONFIG_HOME/niri/config.kdl" ;;
            hyprland) echo "$CONFIG_HOME/hypr/hyprland.lua" ;;
            sway|scroll) echo "$CONFIG_HOME/$c/config" ;;
            mango)    echo "$CONFIG_HOME/mango/config.conf" ;;
            labwc)    printf '%s\n' "$CONFIG_HOME/labwc/rc.xml" "$CONFIG_HOME/labwc/autostart" "$CONFIG_HOME/labwc/environment" ;;
            umbriel)  echo "$CONFIG_HOME/umbriel/config.toml" ;;
            kde)      echo "$CONFIG_HOME/autostart/noctalia.desktop" ;;
        esac
    done
    echo "$CONFIG_HOME/noctalia/10-installer.toml"
    [[ $BAR_PRESET -eq 1 ]] && echo "$CONFIG_HOME/noctalia/20-bar.toml"
    if [[ $WALLPAPERS_ON -eq 1 ]]; then
        echo "$CONFIG_HOME/noctalia/30-wallpaper.toml"
        echo "$TARGET_HOME/Pictures/Wallpapers/noctalia-*.jpg (${#WALLPAPER_TABLE[@]} wallpapers)"
    fi
    true
}

print_plan() {
    fm_resolve
    local home
    if [[ $CREATE_USER -eq 1 ]]; then home="/home/$TARGET_USER"
    else home="$(getent passwd "$TARGET_USER" | cut -d: -f6)"; fi
    TARGET_HOME=$home
    if [[ $IS_ROOT -eq 1 || $CREATE_USER -eq 1 ]]; then CONFIG_HOME="$home/.config"
    else CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"; fi

    echo
    info "Dry run on $FAMILY_LABEL: nothing has been changed. The installer would:"
    [[ $CREATE_USER -eq 1 ]] && echo "  • create the user $TARGET_USER (wheel group, sudo enabled)"
    if [[ $CONFIGS_ONLY -eq 1 ]]; then
        echo "  • install no packages ($FAMILY_NOTE)"
    else
        [[ $FAMILY != arch ]] && echo "  • add the Noctalia package repository for $FAMILY_LABEL"
        collect_packages
        echo "  • install: ${PK_ESSENTIAL[*]}"
        echo "  • install if available: ${PK_OPTIONAL[*]}"
        (( ${#PK_BACKPORTS[@]} )) && echo "  • install from trixie-backports: ${PK_BACKPORTS[*]}"
        [[ $AUR_HELPER != none && $AUR_HELPER != "$EXISTING_HELPER" ]] && echo "  • build $AUR_HELPER from the AUR"
        if needs_aur; then
            local c a=(); for c in "${COMPS[@]}"; do read -ra _t <<< "$(comp_aur_pkgs "$c")"; a+=("${_t[@]}"); done
            echo "  • build from the AUR: ${a[*]}"
        fi
        if [[ $INSTALL_APPS -eq 1 && $BROWSER_APP != none ]]; then
            echo "  • install $(browser_field "$BROWSER_APP" 2) ($(browser_source "$BROWSER_APP"))"
        fi
    fi
    echo "  • write these files (an existing file is backed up next to itself first):"
    local f
    while IFS= read -r f; do
        if [[ -e ${f%% *} ]]; then echo "      $f   (exists: backed up)"; else echo "      $f"; fi
    done < <(planned_files)
    has_comp hyprland && [[ -f $CONFIG_HOME/hypr/hyprland.conf ]] && echo "  • move $CONFIG_HOME/hypr/hyprland.conf aside (Hyprland then reads hyprland.lua)"
    has_comp kde && echo "  • turn on KWin's blur and add a KWin rule opening Noctalia settings maximized"
    [[ $LID_FIX -eq 1 ]] && echo "  • write /etc/systemd/logind.conf.d/10-noctalia-lid.conf (the compositor handles the lid)"
    if [[ $INSTALL_GREETER -eq 1 ]]; then
        echo "  • point greetd ($GREETD_CONF, backed up) at Noctalia Greeter"
        echo "  • give the login screen the same colour theme$([[ $WALLPAPERS_ON -eq 1 ]] && echo " and wallpaper") ($GREETER_STATE/sync.toml, backed up),"
        echo "    and let Noctalia keep it in step (auto_sync; passwordless greeter sync for $TARGET_USER)"
        if [[ -n $CURRENT_DM && $SWITCH_DM -eq 1 ]]; then echo "  • disable $CURRENT_DM and enable greetd"
        elif [[ -z $CURRENT_DM ]]; then echo "  • enable greetd"; fi
    fi
    if [[ $COLOR_THEME == wallpaper ]]; then echo "  • colour theme: generated from the wallpaper (Noctalia, window borders$([[ $DARK_APPS -eq 1 ]] && echo ", GTK/Qt apps") and terminal)"
    else echo "  • colour theme: $(theme_field "$COLOR_THEME" 3) (Noctalia, window borders$([[ $DARK_APPS -eq 1 ]] && echo ", GTK/Qt apps") and terminal)"; fi
    [[ $DARK_APPS -eq 1 ]] && echo "  • dark GTK and Qt apps: adw-gtk3, Papirus icons, Adwaita cursor, qt6ct"
    [[ $FONTS -eq 1 ]] && echo "  • fonts: Inter for the interface, JetBrains Mono Nerd Font for terminals"
    [[ $USER_DIRS -eq 1 ]] && echo "  • create Documents, Downloads, Music, Pictures, Videos…"
    [[ $DT_WALLS -eq 1 ]] && echo "  • download Derek Taylor's wallpaper collection into $home/Pictures/Wallpapers/dt-wallpapers (large)"
    [[ $AVATAR -eq 1 ]] && echo "  • use Noctalia's owl as the profile picture, unless one is already set (~/.face and AccountsService)"
    if [[ $SEE_THROUGH -eq 1 ]] && blur_comp; then
        echo "  • blur behind the terminal and file manager: see-through background for $TERM_APP$([[ $INSTALL_APPS -eq 1 && $FM_APP == luciole ]] && echo " and Luciole") (only if it has no config yet)$([[ -n $(fm_app_id) ]] && echo ", 90% opacity rule for $(fm_field "$FM_APP" 2)")"
    fi
    if [[ $INSTALL_APPS -eq 1 && $FM_APP == luciole ]]; then
        local pc pn; for pc in "${COMPS[@]}"; do pn="$(portal_desktop "$pc")"
            [[ -n $pn ]] && echo "  • make Luciole the Open/Save file picker on $(comp_field "$pc" 2) ($CONFIG_HOME/xdg-desktop-portal/$pn-portals.conf)"
        done
    fi
    [[ $FLATHUB -eq 1 && $CONFIGS_ONLY -eq 0 ]] && echo "  • install Flatpak and add Flathub"
    echo "  • keyboard: $(kb_summary)"
    if outputs_on; then
        local row name w h r sc
        for row in "${OUTPUTS[@]}"; do
            IFS='|' read -r name w h r sc <<< "$row"
            echo "  • display $name: ${w}x${h} at its highest refresh rate, scale $(output_scale "$sc")"
        done
    fi
    local unit what
    while IFS=$'\t' read -r unit _; do echo "  • enable $unit"; done < <(service_plan)
    while IFS=$'\t' read -r f what; do echo "  • write $f: $what"; done < <(nvidia_plan)
    echo "  • keep a record in $home/.local/state/noctalia-installer/manifest, so --uninstall can undo it"
    echo
    echo "Run the same command without --dry-run to install."
}

# ---------- --uninstall: undo the recorded changes ----------
do_uninstall() {
    if [[ $IS_ROOT -eq 1 && -z $TARGET_USER ]]; then
        TARGET_USER="${SUDO_USER:-}"
        if [[ -z $TARGET_USER || $TARGET_USER == root ]]; then
            local found=() m
            for m in /home/*/.local/state/noctalia-installer/manifest; do [[ -f $m ]] && found+=("$(stat -c %U "$m")"); done
            (( ${#found[@]} == 1 )) || die "Pass --user=NAME (install records found for: ${found[*]:-nobody})."
            TARGET_USER=${found[0]}
        fi
    elif [[ $IS_ROOT -eq 0 ]]; then
        TARGET_USER="$(id -un)"
    fi
    id "$TARGET_USER" &>/dev/null || die "User '$TARGET_USER' doesn't exist."
    TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
    local m="$TARGET_HOME/.local/state/noctalia-installer/manifest"
    [[ -s $m ]] || die "No install record for $TARGET_USER ($m). Only installs from v1.0.0 on can be undone."

    # Keep the first record of each thing: the state before the first install.
    local -A seen=()
    local lines=() kind a b key
    while IFS=$'\t' read -r kind a b; do
        case $kind in
            file|moved|sysfile) key="$kind:$a" ;;
            greetd|kde_blur|kde_rule|flathub|greeter_sync) key=$kind ;;
            userdir|gsetting|sysrestore) key="$kind:$a" ;;
            dm_disabled|enabled) key="$kind:$a" ;;
            *) continue ;;
        esac
        [[ -n ${seen[$key]:-} ]] && continue
        seen[$key]=1
        lines+=("$kind"$'\t'"$a"$'\t'"$b")
    done < "$m"
    local pk; pk="$(awk -F'\t' '$1 == "packages" { print $2 }' "$m" | tr ' ' '\n' | awk 'NF && !seen[$0]++' | paste -sd' ' -)"

    info "This puts back what the installer changed for $TARGET_USER:"
    local l
    for l in "${lines[@]}"; do
        IFS=$'\t' read -r kind a b <<< "$l"
        case $kind in
            file)    if [[ $b == - ]]; then echo "  • remove $a"; else echo "  • restore $a from $(basename "$b")"; fi ;;
            moved)   echo "  • move $(basename "$b") back to $a" ;;
            sysfile) echo "  • remove $a" ;;
            greetd)  [[ $a != - ]] && echo "  • restore $GREETD_CONF from its backup" ;;
            dm_disabled) echo "  • re-enable $a" ;;
            enabled) echo "  • disable $a" ;;
            kde_blur) echo "  • set KWin's blur back to how it was" ;;
            kde_rule) echo "  • remove the KWin rule for Noctalia settings" ;;
            userdir) echo "  • remove $a" ;;
            sysrestore) if [[ $b == - ]]; then echo "  • remove $a"; else echo "  • restore $a from its backup"; fi ;;
            gsetting) echo "  • set the $a setting back to $b" ;;
            flathub) echo "  • leave Flathub set up (remove it with: sudo flatpak remote-delete flathub)" ;;
            greeter_sync) echo "  • remove the rule letting $a sync the login screen's look without a password" ;;
        esac
    done
    [[ -n $pk ]] && echo "  Packages stay installed. Remove them yourself if you like: $pk"
    if [[ $ASSUME_YES -eq 0 ]]; then
        local reply; read -r -p "Undo these changes? [y/N] " reply </dev/tty || reply=""
        [[ $reply =~ ^[Yy] ]] || die "Nothing changed."
    fi

    local greetd_enabled_by_us=0
    for l in "${lines[@]}"; do [[ $l == enabled$'\t'greetd.service$'\t'* ]] && greetd_enabled_by_us=1; done
    for l in "${lines[@]}"; do
        IFS=$'\t' read -r kind a b <<< "$l"
        case $kind in
            file)
                if [[ $b == - ]]; then rm -f "$a" && ok "Removed $a"
                elif [[ -f $b ]]; then cp -p "$b" "$a" && ok "Restored $a"
                else warn "Backup $b is gone; left $a as it is"; fi ;;
            moved)
                if [[ -f $b && ! -e $a ]]; then mv "$b" "$a" && ok "Moved $a back"; else warn "Couldn't move $b back to $a"; fi ;;
            sysfile) as_root rm -f "$a" && ok "Removed $a" ;;
            greetd)
                # The first greetd record holds the backup path in field 2.
                if [[ $a != - ]] && as_root test -f "$a"; then as_root cp -p "$a" "$GREETD_CONF" && ok "Restored $GREETD_CONF"; fi ;;
            dm_disabled)
                [[ $greetd_enabled_by_us -eq 1 ]] && { as_root systemctl disable greetd.service || true; }
                as_root systemctl enable "$a" && ok "Re-enabled $a (log in with it after a reboot)" ;;
            enabled) as_root systemctl disable "$a" && ok "Disabled $a" ;;
            kde_blur|kde_rule) undo_kde "$kind" "$a" ;;
            greeter_sync)
                if command -v noctalia-greeter >/dev/null; then
                    as_root noctalia-greeter passwordless-sync disable "$a" >/dev/null 2>&1 \
                        && ok "Removed the greeter sync rule for $a" || warn "Couldn't remove it: sudo noctalia-greeter passwordless-sync disable $a"
                fi ;;
            userdir) rm -rf -- "$a" && ok "Removed $a" ;;
            sysrestore)
                if [[ $b == - ]]; then as_root rm -f "$a" && ok "Removed $a"
                elif as_root test -f "$b"; then as_root cp -p "$b" "$a" && ok "Restored $a"
                else warn "Backup $b is gone; left $a as it is"; fi ;;
            gsetting)
                if command -v gsettings >/dev/null && command -v dbus-run-session >/dev/null; then
                    as_user dbus-run-session -- gsettings set org.gnome.desktop.interface "$a" "$b" 2>/dev/null \
                        && ok "Set $a back to $b" || warn "Couldn't set $a back"
                fi ;;
        esac
    done
    mv "$m" "$m.undone.$(date +%Y%m%d-%H%M%S)"
    ok "Done. Reboot (or log out) to finish."
}
undo_kde() {  # undo_kde KIND VALUE
    local kw kr
    kw="$(command -v kwriteconfig6 || command -v kwriteconfig5)" || return 0
    kr="$(command -v kreadconfig6 || command -v kreadconfig5)" || return 0
    if [[ $1 == kde_blur ]]; then
        if [[ -n $2 ]]; then as_user "$kw" --file kwinrc --group Plugins --key blurEnabled "$2"
        else as_user "$kw" --file kwinrc --group Plugins --key blurEnabled --delete; fi
        ok "KWin blur set back"
        return 0
    fi
    local rules k
    rules="$(as_user "$kr" --file kwinrulesrc --group General --key rules 2>/dev/null || true)"
    rules="$(tr ',' '\n' <<< "$rules" | grep -vx noctalia-settings | paste -sd, -)"
    as_user "$kw" --file kwinrulesrc --group General --key rules "$rules"
    as_user "$kw" --file kwinrulesrc --group General --key count "$(tr ',' '\n' <<< "$rules" | grep -c . || true)"
    for k in Description wmclass wmclassmatch maximizehoriz maximizehorizrule maximizevert maximizevertrule; do
        as_user "$kw" --file kwinrulesrc --group noctalia-settings --key "$k" --delete
    done
    ok "Removed the KWin rule for Noctalia settings"
}

progress() {  # progress PCT STEP_ID "message"
    if [[ $UI == tui ]]; then
        printf '%s %s\n' "$1" "$2" > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
        printf '\n==> [%d%%] %s\n' "$1" "$3"
    else
        info "$3"
    fi
}

run_long() {  # run_long FROM TO STEP_ID "message" cmd...  (TUI: creep the bar while it runs)
    local from=$1 to=$2 id=$3 text=$4; shift 4
    if [[ $UI != tui ]]; then "$@"; return $?; fi
    "$@" & local pid=$! p=$from
    while kill -0 "$pid" 2>/dev/null; do
        progress "$p" "$id" "$text"
        (( p < to - 1 )) && p=$((p + 1))
        sleep 2
    done
    wait "$pid"
}

as_root() { "${SUDO[@]}" "$@"; }

mk_user_dir() {
    local d
    for d in "$@"; do
        if [[ $IS_ROOT -eq 1 ]]; then install -d -o "$TARGET_USER" -g "$TARGET_GROUP" "$d"
        else mkdir -p "$d"; fi
    done
}

put_user_file() {  # put_user_file SRC DEST
    if [[ $IS_ROOT -eq 1 ]]; then install -m 644 -o "$TARGET_USER" -g "$TARGET_GROUP" "$1" "$2"
    else install -m 644 "$1" "$2"; fi
}

LAST_BACKUP="-"
backup_if_exists() {  # sets LAST_BACKUP to the backup's path, or "-"
    LAST_BACKUP="-"
    [[ -f $1 ]] || return 0
    local b n=1; b="$1.bak.$(date +%Y%m%d-%H%M%S)"
    while [[ -e $b ]]; do n=$((n + 1)); b="$1.bak.$(date +%Y%m%d-%H%M%S)-$n"; done   # two runs in one second
    cp -p "$1" "$b"; ok "Backed up $1 -> $b"
    LAST_BACKUP="$b"
}

# ---------- install record (for --uninstall) ----------
# One tab-separated line per change, oldest first, kept across runs in
# ~/.local/state/noctalia-installer/manifest. --uninstall undoes the first
# record of each thing, which is the state before the first install.
MANIFEST=""
manifest_open() {
    local d="$TARGET_HOME/.local/state/noctalia-installer"
    mk_user_dir "$TARGET_HOME/.local" "$TARGET_HOME/.local/state" "$d"
    MANIFEST="$d/manifest"
    [[ -f $MANIFEST ]] || { : > "$MANIFEST"; [[ $IS_ROOT -eq 1 ]] && chown "$TARGET_USER:$TARGET_GROUP" "$MANIFEST"; }
    true
}
rec() {  # rec KIND FIELD...
    [[ -n $MANIFEST ]] || return 0
    local IFS=$'\t'; printf '%s\n' "$*" >> "$MANIFEST"
}
unit_enabled() { [[ $HAS_SYSTEMD -eq 1 ]] && systemctl is-enabled --quiet "$1" 2>/dev/null; }
enable_service() {  # enable_service UNIT — enable for next boot; record it if it was off
    unit_enabled "$1" && return 0
    if as_root systemctl enable "$1"; then rec enabled "$1"; ok "Enabled $1"
    else warn "Couldn't enable $1"; return 1; fi
}

# Set `key = "value"` inside [default_session] of greetd's config,
# keeping every other line/section untouched.
greetd_set() {  # greetd_set key value
    local key="$1" val="$2" tmp
    tmp="$(mktemp)"
    as_root cat "$GREETD_CONF" | awk -v key="$key" -v val="$val" '
        BEGIN { in_ds = 0; done = 0; seen = 0 }
        /^[[:space:]]*\[.*\][[:space:]]*$/ {
            if (in_ds && !done) { print key " = \"" val "\""; done = 1 }
            in_ds = ($0 ~ /^[[:space:]]*\[default_session\][[:space:]]*$/)
            if (in_ds) seen = 1
            print; next
        }
        in_ds && $0 ~ "^[[:space:]]*#?[[:space:]]*" key "[[:space:]]*=" {
            if (!done) { print key " = \"" val "\""; done = 1 }
            next
        }
        { print }
        END {
            if (in_ds && !done) { print key " = \"" val "\""; done = 1 }
            if (!seen) { print ""; print "[default_session]"; print key " = \"" val "\"" }
        }
    ' > "$tmp"
    as_root install -m 644 "$tmp" "$GREETD_CONF"
    rm -f "$tmp"
}

as_user() {  # run as the target user (needed for makepkg / AUR helpers)
    if [[ $IS_ROOT -eq 1 ]]; then
        runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" USER="$TARGET_USER" \
            XDG_CONFIG_HOME="$TARGET_HOME/.config" XDG_DATA_HOME="$TARGET_HOME/.local/share" "$@"
    else "$@"; fi
}

# noctalia_at_least X.Y — the installed Noctalia is X.Y or newer. True when
# it isn't installed (yet), since you'd then install the current release.
noctalia_at_least() {
    local v
    v="$(noctalia --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -n1)" || v=""
    [[ -n $v ]] || return 0
    local a=${v%%.*} b=${v#*.} want_a=${1%%.*} want_b=${1#*.}
    (( a > want_a || (a == want_a && b >= want_b) ))
}

get_cfg() {  # get_cfg REPO_PATH DEST  — from the clone, or download it
    if [[ -n $SCRIPT_DIR && -f $SCRIPT_DIR/configs/$1 ]]; then cp "$SCRIPT_DIR/configs/$1" "$2"
    else curl -fsSL "$REPO_RAW/configs/$1" -o "$2" || die "Could not download configs/$1"; fi
}

# Swap the default apps in a config for the chosen ones; comment out
# the line when "none" was chosen. STYLE: kdl lua hash xml
apply_apps() {  # apply_apps FILE STYLE
    local f=$1 style=$2 app def
    sed -i "s/\balacritty\b/$TERM_APP/g" "$f"
    local bcmd=${BROWSER_CMD:-$BROWSER_APP} fcmd="none"
    [[ $BROWSER_APP == none ]] && bcmd=none
    [[ $FM_APP != none ]] && fcmd="$(fm_command)"
    for def in "nautilus:$fcmd" "firefox:$bcmd"; do
        app=${def#*:}; def=${def%%:*}
        if [[ $app == none ]]; then
            case $style in
                kdl)  sed -i "/\b$def\b/ s|^|//|" "$f" ;;
                lua)  sed -i "/\b$def\b/ s|^|-- |" "$f" ;;
                hash) sed -i "/\b$def\b/ s|^|# |" "$f" ;;
                xml)  sed -i "/\b$def\b/ s|^\(.*\)$|<!-- \1 -->|" "$f" ;;
            esac
        elif [[ $style == kdl && $app == *" "* ]]; then
            # niri's spawn takes each argument as its own string: "kitty" "yazi"
            local q; q="$(printf '"%s" ' $app)"; q=${q% }
            sed -i "s|\"$def\"|$q|g" "$f"
        else
            sed -i "s|\b$def\b|$app|g" "$f"
        fi
    done
    local id=""
    [[ $SEE_THROUGH -eq 1 && $FM_APP != none ]] && id="$(fm_app_id)"
    if [[ -n $id ]]; then sed -i "s#@FM_APP_ID@#$id#; s#  \# @fm\$##" "$f"
    else sed -i '/see-through so the blur shows\|your terminal does this itself\|@FM_APP_ID@\|# @fm$/d' "$f"; fi
}

place_user_file() {  # place_user_file SRC DEST — back up, then install for the user
    mk_user_dir "$(dirname "$2")"
    backup_if_exists "$2"
    put_user_file "$1" "$2"
    rec file "$2" "$LAST_BACKUP"
    ok "Wrote $2"
}

# SwayFX installs itself as "sway"; its version string names it.
is_swayfx() { command -v sway >/dev/null 2>&1 && grep -qi swayfx < <(sway --version 2>/dev/null); }

# Mango 0.18 renamed its options to snake_case (window_rule, is_floating,
# gap_inner_horizontal, ...). Our config uses the new names; older Mango
# gets them translated back.
mango_is_legacy() {
    local v
    v="$(mango -v 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -n1)" || true
    [[ -n $v ]] || return 1
    [[ ${v%%.*} -eq 0 && ${v#*.} -lt 18 ]]
}
mango_legacy_names() {  # mango_legacy_names FILE
    local pair
    for pair in window_rule:windowrule layer_rule:layerrule tag_rule:tagrule \
                is_floating:isfloating app_id:appid no_blur:noblur no_animation:noanim \
                gap_inner_horizontal:gappih gap_inner_vertical:gappiv \
                gap_outer_horizontal:gappoh gap_outer_vertical:gappov \
                border_px:borderpx focus_color:focuscolor border_color:bordercolor \
                maximized_screen_color:maxmizescreencolor root_color:rootcolor \
                numlock_on:numlockon sloppy_focus:sloppyfocus warp_cursor:warpcursor \
                mouse_accel_profile:accel_profile move_client:exchange_client \
                togglemaximizescreen:togglemaxmizescreen; do
        sed -i "s/\b${pair%%:*}\b/${pair#*:}/g" "$1"
    done
    ok "Older Mango found: config written with its option names"
}

# KDE Plasma: turn on KWin's blur effect (Noctalia asks for blur behind its
# bar and panels) and open Noctalia's settings window maximized, like niri.
kde_extras() {
    local kw kr rules
    kw="$(command -v kwriteconfig6 || command -v kwriteconfig5)" || return 0
    kr="$(command -v kreadconfig6 || command -v kreadconfig5)" || return 0
    rec kde_blur "$(as_user "$kr" --file kwinrc --group Plugins --key blurEnabled 2>/dev/null || true)"
    as_user "$kw" --file kwinrc --group Plugins --key blurEnabled true
    rules="$(as_user "$kr" --file kwinrulesrc --group General --key rules 2>/dev/null)" || rules=""
    if [[ ,$rules, != *,noctalia-settings,* ]]; then
        local g=(--file kwinrulesrc --group noctalia-settings)
        as_user "$kw" "${g[@]}" --key Description "Noctalia settings: open maximized"
        as_user "$kw" "${g[@]}" --key wmclass "dev.noctalia.Noctalia"
        as_user "$kw" "${g[@]}" --key wmclassmatch 1
        as_user "$kw" "${g[@]}" --key maximizehoriz true
        as_user "$kw" "${g[@]}" --key maximizehorizrule 3
        as_user "$kw" "${g[@]}" --key maximizevert true
        as_user "$kw" "${g[@]}" --key maximizevertrule 3
        rules="${rules:+$rules,}noctalia-settings"
        as_user "$kw" --file kwinrulesrc --group General --key rules "$rules"
        as_user "$kw" --file kwinrulesrc --group General --key count "$(tr ',' '\n' <<<"$rules" | grep -c .)"
        rec kde_rule noctalia-settings
    fi
    ok "KDE Plasma: blur on, Noctalia settings open maximized"
}

# ---------- keyboard, displays, app theme: shared by every config ----------
kb_options() {  # xkb options from the switch-key and Caps Lock choices
    local xo=()
    if [[ $KB_LAYOUT == *,* ]]; then
        case $KB_SWITCH in
            alt-shift) xo+=(grp:alt_shift_toggle) ;; ctrl-shift) xo+=(grp:ctrl_shift_toggle) ;;
            caps) xo+=(grp:caps_toggle) ;; ralt) xo+=(grp:toggle) ;; menu) xo+=(grp:menu_toggle) ;;
        esac
    fi
    if ! [[ $KB_LAYOUT == *,* && $KB_SWITCH == caps ]]; then
        case $KB_CAPS in escape) xo+=(caps:escape) ;; ctrl) xo+=(ctrl:nocaps) ;; swap) xo+=(caps:swapescape) ;; esac
    fi
    local IFS=,; echo "${xo[*]}"
}
kb_summary() {
    local t=$KB_LAYOUT
    [[ -n $KB_VARIANT ]] && t+=" ($KB_VARIANT)"
    if [[ $KB_LAYOUT == *,* ]]; then
        case $KB_SWITCH in alt-shift) t+=" · Alt+Shift switches" ;; ctrl-shift) t+=" · Ctrl+Shift switches" ;;
            caps) t+=" · Caps Lock switches" ;; ralt) t+=" · Right Alt switches" ;; menu) t+=" · Menu key switches" ;; esac
    fi
    if ! [[ $KB_LAYOUT == *,* && $KB_SWITCH == caps ]]; then
        case $KB_CAPS in escape) t+=" · Caps=Esc" ;; ctrl) t+=" · Caps=Ctrl" ;; swap) t+=" · Caps<>Esc" ;; esac
    fi
    echo "$t"
}
kb_insert() {  # kb_insert FILE ANCHOR_REGEX VARIANT_LINE OPTIONS_LINE — add after the layout line, same indent
    local vline="" oline=""
    [[ -n $KB_VARIANT ]] && vline=$3
    [[ -n $(kb_options) ]] && oline=$4
    [[ -n $vline || -n $oline ]] || return 0
    awk -v re="$2" -v v="$vline" -v o="$oline" '
        { print }
        !done && $0 ~ re {
            match($0, /^[ \t]*/); ind = substr($0, 1, RLENGTH)
            if (v != "") print ind v
            if (o != "") print ind o
            done = 1
        }' "$1" > "$1.kb" && mv "$1.kb" "$1"
}
apply_keyboard() {  # apply_keyboard FILE STYLE
    local f=$1 v=$KB_VARIANT o; o="$(kb_options)"
    case $2 in
        niri)     sed -i "s/layout \"us\"/layout \"$KB_LAYOUT\"/" "$f"
                  kb_insert "$f" '^[ \t]*layout "' "variant \"$v\"" "options \"$o\"" ;;
        hyprland) sed -i "s/kb_layout = \"us\"/kb_layout = \"$KB_LAYOUT\"/" "$f"
                  kb_insert "$f" 'kb_layout = "' "kb_variant = \"$v\"," "kb_options = \"$o\"," ;;
        sway)     sed -i "s/xkb_layout \"us\"/xkb_layout \"$KB_LAYOUT\"/" "$f"
                  kb_insert "$f" '^[ \t]*xkb_layout "' "xkb_variant \"$v\"" "xkb_options \"$o\"" ;;
        mango)    sed -i "s/^xkb_rules_layout=us$/xkb_rules_layout=$KB_LAYOUT/" "$f"
                  kb_insert "$f" '^xkb_rules_layout=' "xkb_rules_variant=$v" "xkb_rules_options=$o" ;;
        umbriel)  sed -i "s/^layout = \"us\"$/layout = \"$KB_LAYOUT\"/" "$f"
                  kb_insert "$f" '^layout = "' "variant = \"$v\"" "options = \"$o\"" ;;
    esac
}
kde_keyboard() {  # Plasma keeps keyboard layouts in kxkbrc
    local kw f="$CONFIG_HOME/kxkbrc" o
    kw="$(command -v kwriteconfig6 || command -v kwriteconfig5)" || return 0
    [[ $KB_LAYOUT == us && -z $KB_VARIANT && -z $(kb_options) ]] && return 0
    backup_if_exists "$f"; rec file "$f" "$LAST_BACKUP"
    o="$(kb_options)"
    as_user "$kw" --file kxkbrc --group Layout --key Use true
    as_user "$kw" --file kxkbrc --group Layout --key LayoutList "$KB_LAYOUT"
    as_user "$kw" --file kxkbrc --group Layout --key VariantList "$KB_VARIANT"
    if [[ -n $o ]]; then
        as_user "$kw" --file kxkbrc --group Layout --key ResetOldOptions true
        as_user "$kw" --file kxkbrc --group Layout --key Options "$o"
    fi
    ok "KDE Plasma: keyboard set to $(kb_summary)"
}

outputs_on() { [[ $SCALE != none ]] && (( ${#OUTPUTS[@]} > 0 )); }
output_scale() { if [[ $SCALE == auto ]]; then echo "$1"; else echo "$SCALE"; fi; }
display_summary() {
    outputs_on || { echo "left to each compositor"; return; }
    local row name w h r sc t=""
    for row in "${OUTPUTS[@]}"; do
        IFS='|' read -r name w h r sc <<< "$row"
        t+="$name $(output_scale "$sc")x  "
    done
    echo "${t%  }"
}
append_outputs() {  # append_outputs FILE STYLE — one block per detected display
    outputs_on || return 0
    local f=$1 row name w h r sc hz mode
    case $2 in
        niri|sway|mango) printf '\n%s Displays (from the installer: native resolution, highest refresh, scale)\n' \
                             "$([[ $2 == niri ]] && echo // || echo '#')" >> "$f" ;;
        hyprland) printf '\n-- Displays (from the installer: native resolution, highest refresh, scale)\n' >> "$f" ;;
        umbriel)  printf '\n# Displays (from the installer: native resolution, highest refresh, scale)\n' >> "$f" ;;
    esac
    for row in "${OUTPUTS[@]}"; do
        IFS='|' read -r name w h r sc <<< "$row"
        sc="$(output_scale "$sc")"
        hz=""; (( r > 0 )) && hz="$(printf '%d.%03d' $(( r / 1000 )) $(( r % 1000 )))"
        case $2 in
            niri)     printf 'output "%s" {\n    mode "%sx%s"\n    scale %s\n}\n' "$name" "$w" "$h" "$sc" ;;
            hyprland) mode=preferred; [[ -n $hz ]] && mode="${w}x${h}@${hz}"
                      printf 'hl.monitor({ output = "%s", mode = "%s", position = "auto", scale = %s })\n' "$name" "$mode" "$sc" ;;
            sway)     printf 'output %s mode %sx%s scale %s\n' "$name" "$w" "$h" "$sc" ;;
            # refresh:1000 picks the mode nearest to 1000 Hz: the highest one
            mango)    printf 'monitor_rule=name:^%s$,width:%s,height:%s,refresh:1000,scale:%s\n' "$name" "$w" "$h" "$sc" ;;
            # Umbriel tries any mode it's given as a custom mode, so name the real refresh rate
            umbriel)  printf '\n[output.%s]\nmode = "%sx%s%s"\nscale = %s\n' "$name" "$w" "$h" "${hz:+@$hz}" "$sc" ;;
            # separate calls: a refresh wlr-randr can't match mustn't cost the scale
            labwc)    [[ -n $hz ]] && printf 'wlr-randr --output %s --mode %sx%s@%sHz >/dev/null 2>&1\n' "$name" "$w" "$h" "$hz"
                      printf 'wlr-randr --output %s --scale %s >/dev/null 2>&1\n' "$name" "$sc" ;;
        esac
    done >> "$f"
}
drop_qt_theme() {  # no app theme: don't point Qt at qt6ct
    [[ $DARK_APPS -eq 1 ]] && return 0
    sed -i 's/^set \$env env.*$/set $env env/' "$1"
    sed -i '/QT_QPA_PLATFORMTHEME/d' "$1"
}

write_comp_config() {  # write_comp_config ID
    local id=$1 w="$TMP_DIR/cfg-$1"
    mkdir -p "$w"
    case $id in
        niri)
            get_cfg niri/config.kdl "$w/config.kdl"
            apply_keyboard "$w/config.kdl" niri
            apply_apps "$w/config.kdl" kdl
            drop_qt_theme "$w/config.kdl"
            append_outputs "$w/config.kdl" niri
            place_user_file "$w/config.kdl" "$CONFIG_HOME/niri/config.kdl" ;;
        hyprland)
            get_cfg hyprland/hyprland.lua "$w/hyprland.lua"
            apply_keyboard "$w/hyprland.lua" hyprland
            apply_apps "$w/hyprland.lua" lua
            drop_qt_theme "$w/hyprland.lua"
            append_outputs "$w/hyprland.lua" hyprland
            # Noctalia's Hyprland setup uses the Lua config; move an old
            # hyprland.conf aside (backed up) so it can't take over.
            if [[ -f $CONFIG_HOME/hypr/hyprland.conf ]]; then
                local moved; moved="$CONFIG_HOME/hypr/hyprland.conf.bak.$(date +%Y%m%d-%H%M%S)"
                mv "$CONFIG_HOME/hypr/hyprland.conf" "$moved"
                rec moved "$CONFIG_HOME/hypr/hyprland.conf" "$moved"
                warn "Moved your hyprland.conf aside (backup next to it); Hyprland now uses hyprland.lua."
            fi
            place_user_file "$w/hyprland.lua" "$CONFIG_HOME/hypr/hyprland.lua" ;;
        sway|scroll)
            get_cfg "$id/config" "$w/config"
            apply_keyboard "$w/config" sway
            apply_apps "$w/config" hash
            drop_qt_theme "$w/config"
            append_outputs "$w/config" sway
            # SwayFX understands blur, corners and shadows; plain Sway doesn't.
            if [[ $id == sway ]] && is_swayfx; then
                get_cfg sway/swayfx-effects "$w/fx"
                cat "$w/fx" >> "$w/config"
                ok "SwayFX found: blur, rounded corners and shadows turned on"
            fi
            if [[ $LID_FIX -eq 1 ]]; then
                printf '\n# Lock and suspend on lid close (Noctalia)\nbindswitch --locked lid:on exec noctalia msg session lock-and-suspend\n' >> "$w/config"
            fi
            place_user_file "$w/config" "$CONFIG_HOME/$id/config" ;;
        mango)
            get_cfg mango/config.conf "$w/config.conf"
            apply_keyboard "$w/config.conf" mango
            apply_apps "$w/config.conf" hash
            drop_qt_theme "$w/config.conf"
            if mango_is_legacy; then
                mango_legacy_names "$w/config.conf"
                outputs_on && warn "Older Mango: set display scale yourself (its monitor rules use a different format)."
            else
                append_outputs "$w/config.conf" mango
            fi
            place_user_file "$w/config.conf" "$CONFIG_HOME/mango/config.conf" ;;
        labwc)
            get_cfg labwc/rc.xml "$w/rc.xml"
            apply_apps "$w/rc.xml" xml
            place_user_file "$w/rc.xml" "$CONFIG_HOME/labwc/rc.xml"
            # autostart / environment: add our lines, keep the user's others.
            local f
            # Our lines sit between markers, so a rerun replaces them.
            f="$CONFIG_HOME/labwc/autostart"
            : > "$w/outputs"; append_outputs "$w/outputs" labwc
            {
                [[ -f $f ]] && sed '/^# >>> noctalia-installer/,/^# <<< noctalia-installer/d' "$f"
                echo "# >>> noctalia-installer"
                cat "$w/outputs"
                [[ -f $f ]] && grep -q '^[^#]*\bnoctalia\b' <(sed '/^# >>> noctalia-installer/,/^# <<< noctalia-installer/d' "$f") \
                    || { get_cfg labwc/autostart "$w/autostart.ours"; grep -v '^#' "$w/autostart.ours"; }
                echo "# <<< noctalia-installer"
            } > "$w/autostart"
            place_user_file "$w/autostart" "$f"
            f="$CONFIG_HOME/labwc/environment"
            get_cfg labwc/environment "$w/environment.ours"
            sed -i "s/^XKB_DEFAULT_LAYOUT=us$/XKB_DEFAULT_LAYOUT=$KB_LAYOUT/" "$w/environment.ours"
            [[ -n $KB_VARIANT ]] && echo "XKB_DEFAULT_VARIANT=$KB_VARIANT" >> "$w/environment.ours"
            [[ -n $(kb_options) ]] && echo "XKB_DEFAULT_OPTIONS=$(kb_options)" >> "$w/environment.ours"
            drop_qt_theme "$w/environment.ours"
            {
                [[ -f $f ]] && grep -Ev '^(XKB_DEFAULT_(LAYOUT|VARIANT|OPTIONS)|QT_QPA_PLATFORMTHEME|XCURSOR_(THEME|SIZE))=' "$f"
                grep -v '^#' "$w/environment.ours"
            } > "$w/environment" || true
            place_user_file "$w/environment" "$f" ;;
        umbriel)
            get_cfg umbriel/config.toml "$w/config.toml"
            apply_keyboard "$w/config.toml" umbriel
            apply_apps "$w/config.toml" hash
            drop_qt_theme "$w/config.toml"
            append_outputs "$w/config.toml" umbriel
            place_user_file "$w/config.toml" "$CONFIG_HOME/umbriel/config.toml" ;;
        kde)
            get_cfg kde/noctalia.desktop "$w/noctalia.desktop"
            place_user_file "$w/noctalia.desktop" "$CONFIG_HOME/autostart/noctalia.desktop"
            kde_extras
            kde_keyboard
            warn "KDE Plasma: Noctalia autostarts, but screenshots and clipboard history are limited there. Add shortcuts (noctalia msg ...) in System Settings." ;;
    esac
}

# makepkg, yay and paru call sudo themselves, many times. Behind the
# installer's screen those calls can't reuse your sudo login (each would
# ask for the password again, unseen), so while installing, the user
# gets sudo without a password. The rule is checked with visudo first and
# removed when the installer exits, however it exits.
sudo_rule_open() {  # sudo_rule_open USER
    local tmp="$TMP_DIR/sudoers"
    printf '# noctalia-installer: removed when the installer exits\n%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$1" > "$tmp"
    if command -v visudo >/dev/null || [[ -x /usr/sbin/visudo ]]; then
        as_root "$(command -v visudo || echo /usr/sbin/visudo)" -cqf "$tmp" || return 0
    fi
    as_root install -m 0440 -o root -g root "$tmp" "$SUDOERS_TMP"
}
sudo_rule_close() { as_root rm -f "$SUDOERS_TMP"; }
# Root installs build AUR packages as the target user.
aur_sudo_open()  { [[ $IS_ROOT -eq 1 ]] || return 0; sudo_rule_open "$TARGET_USER"; }
aur_sudo_close() { [[ $IS_ROOT -eq 1 ]] || return 0; sudo_rule_close; }

install_browser() {
    local id=$BROWSER_APP src pkg bin fp
    src="$(browser_source "$id")"
    case $src in
        repo)
            if [[ $FAMILY == arch ]]; then pkg="$(browser_field "$id" 4)"
            elif [[ $FAMILY == gentoo ]]; then pkg="$(pkgs "$id")"
            else pkg="$(browser_field "$id" 6)"; fi
            pm_install "$pkg" ;;
        aur)
            aur_sudo_open
            aur_install "$(browser_field "$id" 5)" || { aur_sudo_close; return 1; }
            aur_sudo_close ;;
        flatpak)
            fp="$(browser_field "$id" 8)"
            command -v flatpak >/dev/null || pm_install "$( [[ $FAMILY == gentoo ]] && echo sys-apps/flatpak || echo flatpak )"
            as_root flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
            as_root flatpak install -y --noninteractive flathub "$fp"
            BROWSER_CMD="$FLATPAK_BIN/$fp"; echo "$BROWSER_CMD" > "$TMP_DIR/browser_cmd"
            ok "Installed $(browser_field "$id" 2) from Flathub ($fp)"
            [[ $id == mullvad ]] && warn "Mullvad Browser's Flatpak is a community build, not made by Mullvad."
            return 0 ;;
    esac
    # Native package: use whichever of its known commands exists.
    for bin in $(browser_field "$id" 7); do
        if command -v "$bin" >/dev/null || [[ -x /usr/bin/$bin ]]; then BROWSER_CMD=$bin; break; fi
    done
    [[ -n $BROWSER_CMD ]] || { BROWSER_CMD="$(browser_field "$id" 7)"; BROWSER_CMD=${BROWSER_CMD%% *}
        warn "Couldn't find the $(browser_field "$id" 2) command after installing; Mod+B runs '$BROWSER_CMD'."; }
    echo "$BROWSER_CMD" > "$TMP_DIR/browser_cmd"
    ok "Installed $(browser_field "$id" 2) ($src): Mod+B runs $BROWSER_CMD"
}

install_aur_helper() {
    # Both are built from source from the AUR:
    #   sudo pacman -S --needed git base-devel
    #   git clone https://aur.archlinux.org/yay.git   (or paru.git)
    #   cd yay && makepkg -si
    # makepkg -s pulls in the build tools: go for yay, rust (cargo) for paru.
    # If building from source fails (it compiles Go or Rust), the prebuilt
    # $AUR_HELPER-bin package from the AUR is tried next.
    local d pkg; d="$(mktemp -d)"
    [[ $IS_ROOT -eq 1 ]] && chown "$TARGET_USER:$TARGET_GROUP" "$d"
    pm_install git base-devel || return 1
    for pkg in "$AUR_HELPER" "$AUR_HELPER-bin"; do
        echo "==> Building $pkg from the AUR"
        rm -rf "${d:?}/$pkg"
        if as_user git clone --depth 1 "https://aur.archlinux.org/$pkg.git" "$d/$pkg" </dev/null \
            && ( cd "$d/$pkg" && as_user makepkg -si --noconfirm --needed </dev/null ) \
            && command -v "$AUR_HELPER" >/dev/null; then
            break
        fi
        echo "==> Building $pkg failed"
    done
    rm -rf "$d"
    command -v "$AUR_HELPER" >/dev/null || return 1
    ok "Installed $AUR_HELPER"
}

aur_install() {  # aur_install PKG...
    local flags=(-S --needed --noconfirm)
    case $AUR_HELPER in
        yay)  flags+=(--answerdiff None --answerclean None --answeredit None --removemake) ;;
        paru) flags+=(--skipreview --removemake) ;;
    esac
    as_user "$AUR_HELPER" "${flags[@]}" "$@" </dev/null   # nothing may wait for input behind the UI
}

# The install steps as a standalone script, so the TUI can run them in a
# session of their own (setsid): with no terminal at all, nothing behind the
# UI can stop and wait for a key (a password or "press Enter" prompt fails
# at once instead), and nothing in it can draw over the UI.
steps_script() {
    local v d f
    printf 'set -u -o pipefail\n'
    shopt -p
    for v in $(compgen -v); do
        case $v in
            BASH*|EUID|UID|PPID|SHELLOPTS|GROUPS|FUNCNAME|DIRSTACK|PIPESTATUS|RANDOM|SRANDOM|SECONDS|LINENO|HISTCMD|EPOCH*|COLUMNS|LINES|OPTIND|OPTARG|OPTERR|_|SHLVL|IFS|PWD|OLDPWD|PS[0-4]|v|d|f) continue ;;
        esac
        d="$(declare -p "$v" 2>/dev/null)" || continue
        f=${d#declare -}; f=${f%% *}
        [[ $f == *r* ]] && continue    # readonly
        printf '%s\n' "$d"
    done
    declare -f
    printf 'run_steps\n'
}
# Can the steps use sudo without a terminal? (the temporary rule is in place)
detached_sudo_ok() { [[ $IS_ROOT -eq 1 || $CONFIGS_ONLY -eq 1 ]] || setsid -w sudo -n true </dev/null >/dev/null 2>&1; }

run_steps() {
    set -e

    if [[ $CREATE_USER -eq 1 ]]; then
        progress 2 user "Creating user $TARGET_USER…"
        command -v useradd >/dev/null || die "useradd isn't available here; create the user yourself and run with --user=NAME."
        command -v sudo >/dev/null || [[ $CONFIGS_ONLY -eq 1 ]] || pm_install "$(pkgs sudo)"
        getent group wheel >/dev/null || groupadd wheel
        useradd -m -G wheel -s /bin/bash "$TARGET_USER"
        printf '%s:%s\n' "$TARGET_USER" "$NEW_USER_PASS" | chpasswd
        NEW_USER_PASS=""
        echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel
        chmod 440 /etc/sudoers.d/10-wheel
        ok "Created $TARGET_USER (wheel, sudo enabled)"
    fi
    TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
    TARGET_GROUP="$(id -gn "$TARGET_USER")"
    [[ -d $TARGET_HOME ]] || die "Home directory for $TARGET_USER not found."
    if [[ $IS_ROOT -eq 1 ]]; then CONFIG_HOME="$TARGET_HOME/.config"
    else CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"; fi
    NOCTALIA_DIR="$CONFIG_HOME/noctalia"
    manifest_open
    fm_resolve
    [[ $IS_ROOT -eq 0 && $CONFIGS_ONLY -eq 0 ]] && sudo_rule_open "$(id -un)"
    rec run "$(date +%Y-%m-%dT%H:%M:%S)" "$VERSION" "${COMPS[*]}"

    # --- packages ---
    if [[ $CONFIGS_ONLY -eq 0 ]]; then
        if [[ $FAMILY != arch ]]; then
            run_long 3 8 repos "Adding the Noctalia repository for $FAMILY_LABEL…" setup_repos \
                || die "Adding the repository failed — see $LOG"
        fi

        local essential=() optional=() backports=() p
        collect_packages
        essential=("${PK_ESSENTIAL[@]}"); optional=("${PK_OPTIONAL[@]}")
        (( ${#PK_BACKPORTS[@]} )) && backports=("${PK_BACKPORTS[@]}")

        # Look every package up in the repositories: stop on a missing
        # essential one, skip (and report) missing optional ones.
        progress 9 pkgs "Checking packages…"
        local install=() missing=()
        # The repositories are set up now, so ask the package manager directly.
        for p in "${essential[@]}"; do
            pm_has "$p" || die "$p isn't available in your repositories on $FAMILY_LABEL."
            install+=("$p")
        done
        for p in "${optional[@]}"; do
            [[ " ${backports[*]} " == *" $p "* ]] && continue
            if pm_has "$p"; then install+=("$p"); else missing+=("$p"); fi
        done
        mapfile -t install < <(printf '%s\n' "${install[@]}" | awk 'NF && !seen[$0]++')
        (( ${#missing[@]} )) && warn "Not in your repositories, skipped: ${missing[*]}"

        run_long 10 55 pkgs "Installing packages (this can take a while)…" pm_install "${install[@]}" \
            || die "Installing packages failed — see $LOG"
        if (( ${#backports[@]} )); then
            as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y -t trixie-backports "${backports[@]}" \
                || die "Installing ${backports[*]} from trixie-backports failed — see $LOG"
        fi
        rec packages "${install[*]} ${backports[*]}"
        ok "Packages installed"
    fi

    # --- AUR helper and AUR packages ---
    if [[ $AUR_HELPER != none ]]; then
        aur_sudo_open
        if [[ $AUR_HELPER != "$EXISTING_HELPER" ]]; then
            if ! run_long 56 62 helper "Building $AUR_HELPER from the AUR…" install_aur_helper; then
                warn "Couldn't build $AUR_HELPER (or $AUR_HELPER-bin) from the AUR; carrying on without AUR packages. Details: $LOG"
                AUR_FAILED=1
            fi
        fi
        if needs_aur; then
            local aurp=()
            for c in "${COMPS[@]}"; do
                # shellcheck disable=SC2207
                aurp+=($(comp_aur_pkgs "$c"))
            done
            if [[ ${AUR_FAILED:-0} -eq 1 ]]; then
                warn "Skipped ${aurp[*]} (no AUR helper). Their configs are written; install them later with yay or paru."
            elif run_long 62 72 aur "Building ${aurp[*]} from the AUR (this can take a while)…" aur_install "${aurp[@]}"; then
                ok "Built ${aurp[*]}"
            else
                warn "Building ${aurp[*]} from the AUR failed; their configs are written, install them later with $AUR_HELPER. Details: $LOG"
            fi
        fi
        aur_sudo_close
        [[ ${AUR_FAILED:-0} -eq 1 ]] && AUR_HELPER=none   # e.g. an AUR browser then comes from Flathub
    fi

    # --- browser: distribution package, AUR (Arch), or Flathub ---
    if [[ $INSTALL_APPS -eq 1 && $BROWSER_APP != none && $CONFIGS_ONLY -eq 0 ]]; then
        run_long 72 73 browser "Installing $(browser_field "$BROWSER_APP" 2)…" install_browser \
            || warn "Installing $(browser_field "$BROWSER_APP" 2) failed; install it yourself later. Details: $LOG"
        # run_long may run it in the background, so the command comes back via a file
        BROWSER_CMD="$(cat "$TMP_DIR/browser_cmd" 2>/dev/null)"
    elif [[ $BROWSER_APP != none ]]; then
        BROWSER_CMD="$(browser_field "$BROWSER_APP" 7)"; BROWSER_CMD=${BROWSER_CMD%% *}
    fi

    if [[ $FAMILY == arch ]] && { pacman -Qq noctalia-shell &>/dev/null || pacman -Qq noctalia-shell-git &>/dev/null; }; then
        warn "Noctalia v4 (noctalia-shell) is still installed. Remove it once v5 works: sudo pacman -Rns noctalia-shell noctalia-qs"
    fi

    # --- configs ---
    progress 74 files "Writing compositor configs…"
    mk_user_dir "$CONFIG_HOME" "$NOCTALIA_DIR" \
        "$TARGET_HOME/Pictures" "$TARGET_HOME/Pictures/Screenshots" "$TARGET_HOME/Pictures/Wallpapers"
    for c in "${COMPS[@]}"; do write_comp_config "$c"; done
    luciole_portal

    set_avatar
    local toml="$TMP_DIR/10-installer.toml"
    {
        echo "# Written by noctalia-installer/install.sh"
        echo "[shell]"
        if has_comp niri && [[ $TYPE_TO_LAUNCH -eq 1 ]]; then
            echo "niri_overview_type_to_launch_enabled = true"
            echo "niri_overview_close_on_launch_enabled = true"
        fi
        if has_comp umbriel && [[ $TYPE_TO_LAUNCH -eq 1 ]]; then
            echo "umbriel_overview_type_to_launch_enabled = true"
            echo "umbriel_overview_close_on_launch_enabled = true"
        fi
        [[ $POLKIT_AGENT -eq 1 ]] && echo "polkit_agent = true"
        [[ -n $AVATAR_TOML ]] && echo "avatar_path = \"$AVATAR_TOML\""
        true
    } > "$toml"
    # Older versions of this installer wrote 10-niri.toml; replace it.
    if [[ -f $NOCTALIA_DIR/10-niri.toml ]] && grep -q 'noctalia-niri-config-setup' "$NOCTALIA_DIR/10-niri.toml"; then
        rm -f "$NOCTALIA_DIR/10-niri.toml"
    fi
    place_user_file "$toml" "$NOCTALIA_DIR/10-installer.toml"
    write_theme_toml "$TMP_DIR/40-theme.toml"
    place_user_file "$TMP_DIR/40-theme.toml" "$NOCTALIA_DIR/40-theme.toml"
    if [[ -f $TARGET_HOME/.local/state/noctalia/settings.toml ]] && grep -q '^\[theme' "$TARGET_HOME/.local/state/noctalia/settings.toml"; then
        warn "A theme you picked in Noctalia earlier overrides this one (~/.local/state/noctalia/settings.toml)."
    fi

    if [[ $WALLPAPERS_ON -eq 1 ]]; then
        local wdir="$TARGET_HOME/Pictures/Wallpapers" row id
        for row in "${WALLPAPER_TABLE[@]}"; do
            id=${row%%|*}
            get_cfg "wallpapers/noctalia-$id.jpg" "$TMP_DIR/noctalia-$id.jpg"
            [[ -e $wdir/noctalia-$id.jpg ]] || rec file "$wdir/noctalia-$id.jpg" -
            put_user_file "$TMP_DIR/noctalia-$id.jpg" "$wdir/noctalia-$id.jpg"
        done
        ok "Copied ${#WALLPAPER_TABLE[@]} wallpapers to $wdir"
        printf '# Written by noctalia-installer/install.sh\n[wallpaper]\ndirectory = "%s"\n\n[wallpaper.default]\npath = "%s"\n' \
            "$wdir" "$wdir/noctalia-$WALLPAPER.jpg" > "$TMP_DIR/30-wallpaper.toml"
        place_user_file "$TMP_DIR/30-wallpaper.toml" "$NOCTALIA_DIR/30-wallpaper.toml"
        if [[ -f $TARGET_HOME/.local/state/noctalia/settings.toml ]] && grep -q '^\[wallpaper' "$TARGET_HOME/.local/state/noctalia/settings.toml"; then
            warn "A wallpaper you picked in Noctalia earlier overrides this one (~/.local/state/noctalia/settings.toml); pick a new one in Noctalia's wallpaper panel."
        fi
    fi

    if [[ $BAR_PRESET -eq 1 ]]; then
        get_cfg noctalia/20-bar.toml "$TMP_DIR/20-bar.toml"
        # layer = "auto" is new in Noctalia 5.6; older versions warn about it.
        noctalia_at_least 5.6 && sed -i 's/^#layer = "auto"$/layer = "auto"/' "$TMP_DIR/20-bar.toml"
        place_user_file "$TMP_DIR/20-bar.toml" "$NOCTALIA_DIR/20-bar.toml"
        if [[ -f $TARGET_HOME/.local/state/noctalia/settings.toml ]] && grep -q '^\[bar' "$TARGET_HOME/.local/state/noctalia/settings.toml"; then
            warn "Bar settings you changed in Noctalia's Settings window override the bar preset (~/.local/state/noctalia/settings.toml)."
        fi
    fi

    # --- validation (only compositors that can check a config offline) ---
    progress 78 check "Validating configs…"
    if has_comp niri && command -v niri >/dev/null; then
        if niri validate -c "$CONFIG_HOME/niri/config.kdl"; then ok "niri config is valid"
        else warn "niri validate failed. If it mentions blur or background-effect, update niri. Details in $LOG"; fi
    fi
    if command -v noctalia >/dev/null; then
        if as_user env XDG_CONFIG_HOME="$CONFIG_HOME" noctalia config validate; then ok "Noctalia config is valid"
        else warn "noctalia config validate reported problems in $NOCTALIA_DIR. Details in $LOG"; fi
    fi
    for c in sway scroll; do
        has_comp "$c" && command -v "$c" >/dev/null || continue
        if "$c" -C -c "$CONFIG_HOME/$c/config"; then ok "$c config is valid"
        else warn "$c -C reported problems with $CONFIG_HOME/$c/config. Details in $LOG"; fi
    done

    if [[ $LID_FIX -eq 1 ]]; then
        progress 80 lid "Configuring lid close…"
        as_root mkdir -p /etc/systemd/logind.conf.d
        as_root test -e /etc/systemd/logind.conf.d/10-noctalia-lid.conf || rec sysfile /etc/systemd/logind.conf.d/10-noctalia-lid.conf
        printf '[Login]\nHandleLidSwitch=ignore\nHandleLidSwitchExternalPower=ignore\n' \
            | as_root tee /etc/systemd/logind.conf.d/10-noctalia-lid.conf >/dev/null
        ok "Lid close is handled by the compositor and Noctalia (after reboot)"
    fi

    if [[ $INSTALL_GREETER -eq 1 ]]; then
        progress 84 greeter "Configuring greetd for Noctalia Greeter…"
        local session
        session="$(command -v noctalia-greeter-session || echo /usr/bin/noctalia-greeter-session)"
        [[ -x $session ]] || die "noctalia-greeter-session not found at $session"
        as_root mkdir -p /etc/greetd
        if as_root test -f "$GREETD_CONF"; then
            local gbak; gbak="$GREETD_CONF.bak.$(date +%Y%m%d-%H%M%S)"
            as_root cp -p "$GREETD_CONF" "$gbak"
            rec greetd "$gbak"
        else
            printf '[terminal]\nvt = 1\n\n[default_session]\n' | as_root tee "$GREETD_CONF" >/dev/null
            rec greetd -
        fi
        local guser
        guser="$(as_root awk '/^\[default_session\]/{d=1;next} /^\[/{d=0} d && /^[[:space:]]*user[[:space:]]*=/{gsub(/.*=[[:space:]]*"|".*/,""); print; exit}' "$GREETD_CONF")"
        if [[ $FAMILY == debian ]]; then
            ok "Debian's noctalia-greeter package configures greetd itself"
        else
            greetd_set command "$session"
            [[ -z $guser ]] && { greetd_set user "greeter"; guser=greeter; }
            ok "greetd starts $session as '$guser'"
        fi
        guser=${guser:-greeter}
        id "$guser" &>/dev/null || die "greetd's user '$guser' doesn't exist."
        as_root systemd-tmpfiles --create
        if as_root env GREETER_USER="$guser" noctalia-greeter-apply-appearance --setup-system; then
            ok "Greeter config initialised"
        else
            warn "Greeter setup helper failed; run: sudo noctalia-greeter-apply-appearance --setup-system"
        fi
        greeter_match_theme "$guser"

        progress 95 dm "Enabling the login screen…"
        if [[ -n $CURRENT_DM && $SWITCH_DM -eq 1 ]]; then
            as_root systemctl disable "$CURRENT_DM"
            rec dm_disabled "$CURRENT_DM"
            ok "Disabled $CURRENT_DM"
        fi
        if [[ -z $CURRENT_DM || $SWITCH_DM -eq 1 ]]; then
            enable_service greetd.service
            echo 1 > "$TMP_DIR/greeter_enabled"
        else
            warn "Kept $CURRENT_DM; greetd was not enabled (two login managers would conflict)."
        fi
    fi

    if [[ $FLATHUB -eq 1 && $CONFIGS_ONLY -eq 0 ]]; then
        progress 96 flathub "Adding Flathub…"
        setup_flathub
    fi
    progress 96 look "Theming apps, fonts and folders…"
    apply_look
    see_through_apps
    if [[ $DT_WALLS -eq 1 ]]; then
        run_long 96 97 dtwalls "Downloading DT's wallpaper collection (large, this can take a while)…" install_dt_walls
    fi

    if [[ $SERVICES -eq 1 ]]; then
        progress 97 services "Enabling desktop services…"
        local unit
        while IFS=$'\t' read -r unit _; do enable_service "$unit" || true; done < <(service_plan)
    fi
    if [[ $NVIDIA_FIX -eq 1 ]]; then
        progress 98 nvidia "Applying NVIDIA tweaks…"
        apply_nvidia
    elif [[ $NVIDIA_GPU -eq 1 && $NVIDIA_DRIVER -eq 0 && $CONFIGS_ONLY -eq 0 ]]; then
        warn "NVIDIA card found without NVIDIA's driver loaded. If the desktop is slow or blank, install your distribution's NVIDIA driver."
    fi

    if [[ $CONFIGS_ONLY -eq 1 ]]; then
        local need=() c
        for c in "${COMPS[@]}"; do need+=("$(comp_field "$c" 2)"); done
        warn "Configs only: ${FAMILY_NOTE} Install Noctalia and ${need[*]} yourself: https://docs.noctalia.dev/noctalia/getting-started/installation/"
    fi
    [[ $IS_ROOT -eq 0 && $CONFIGS_ONLY -eq 0 ]] && sudo_rule_close
    progress 100 "done" "Done."
}

# ---------- live install screen ----------
log_tail() {  # last N readable log lines, trimmed to width
    tail -c 6000 "$LOG" 2>/dev/null | tr '\r' '\n' | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g' \
        | grep -v '^[[:space:]]*$' | grep -v '^==> \[' | tail -n "$1" | cut -c1-"$(( COLS - 10 ))" \
        | if [[ $IS_CONSOLE -eq 1 ]]; then sed 's/✓/√/g; s/✗/x/g; s/—/-/g; s/…/.../g'; else cat; fi
}

render_install() {  # render_install PID
    local pid=$1 frame=0 pct=0 cur="" i label row line fill w=$(( COLS - 16 ))
    printf '\e[?25l' >/dev/tty
    stty -echo -icanon </dev/tty 2>/dev/null || true   # keys pressed now must not print
    screen "Install" "Installing your desktop" "This can take a while. Please keep this terminal open."
    footer "${SYM_BUL}" "installing, keys are disabled until it finishes"
    while true; do
        [[ -f $STATE ]] && read -r pct cur < "$STATE" || true
        local running=0; kill -0 "$pid" 2>/dev/null && running=1
        local cur_idx=-1
        for i in "${!INSTALL_STEPS[@]}"; do [[ ${INSTALL_STEPS[i]%%|*} == "$cur" ]] && cur_idx=$i; done
        [[ $cur == "done" ]] && cur_idx=${#INSTALL_STEPS[@]}

        # Small terminals: show a window of steps around the current one,
        # so the progress bar and log lines always fit above the footer.
        local n=${#INSTALL_STEPS[@]} fit=$(( ROWS - 15 )) first=0 last
        (( fit < 3 )) && fit=3
        if (( n > fit )); then
            first=$(( cur_idx - 2 )); (( first > n - fit )) && first=$(( n - fit )); (( first < 0 )) && first=0
        fi
        last=$(( first + (n < fit ? n : fit) - 1 ))
        row=9
        for i in "${!INSTALL_STEPS[@]}"; do
            (( i < first || i > last )) && continue
            label="${INSTALL_STEPS[i]#*|}"
            if (( i < cur_idx )); then line="${T}${SYM_DONE}${R}  ${D}${label}${R}"
            elif (( i == cur_idx )); then
                if [[ $running -eq 1 ]]; then line="${P}${SPIN[frame % ${#SPIN[@]}]}${R}  ${X}${B}${label}${R}"
                else line="${E}${SYM_FAIL}${R}  ${E}${label}${R}"; fi
            else line="${O}${SYM_TODO}${R}  ${D}${label}${R}"; fi
            at "$row" 5; out "${line}${EL}"; row=$((row + 1))
        done

        fill=$(( pct * w / 100 ))
        at $(( row + 1 )) 5
        out "${P}$(rep "$BAR_ON" "$fill")${R}${O}$(rep "$BAR_OFF" $(( w - fill )))${R} ${X}${B}$(printf '%3d%%' "$pct")${R}${EL}"

        local lrow=$(( row + 3 )) nlog
        nlog=$(( ROWS - 1 - lrow )); (( nlog > 4 )) && nlog=4
        if (( nlog > 0 )); then
            while IFS= read -r line; do
                at "$lrow" 5; out "${D}${line}${R}${EL}"; lrow=$((lrow + 1))
            done < <(log_tail "$nlog")
        fi

        [[ $running -eq 0 ]] && break
        frame=$((frame + 1)); sleep 0.15
    done
    # Drop anything typed during the install, then restore the terminal.
    while IFS= read -rsn1 -t 0.01 _ </dev/tty; do :; done
    stty echo icanon </dev/tty 2>/dev/null || true
    printf '\e[?25h' >/dev/tty
}

scr_failed() {
    screen "Install" "Installation failed" "Nothing after the failed step was changed."
    at 6 3; out "${E}${B}${SYM_FAIL} Installation failed${R}"
    local lines=() l
    while IFS= read -r l; do lines+=("${D}${l}${R}"); done < <(log_tail 9)
    card 8 "${X}Last lines of the log${R}" "" "${lines[@]}"
    at 21 5; out "${D}Full log: ${X}${LOG}${R}"
    press_continue 22 "Exit" 0
}

scr_done() {
    local login
    local first_name first_cmd
    first_name="$(comp_field "${COMPS[0]}" 2)"; first_cmd="$(comp_cmd "${COMPS[0]}")"
    if [[ $CONFIGS_ONLY -eq 1 ]]; then login="Configs written. Install Noctalia and ${P}${first_name}${R}${X}, then run ${P}${first_cmd}${R}"
    elif [[ $GREETER_ENABLED -eq 1 ]]; then login="Reboot, pick ${P}${first_name}${R}${X} (or another session) in Noctalia Greeter"
    elif [[ -n $CURRENT_DM ]]; then login="Log out and pick ${P}${first_name}${R}${X} in ${CURRENT_DM}"
    else login="Log in on a TTY as ${P}${TARGET_USER}${R}${X} and run ${P}${first_cmd}${R}"; fi

    cls; header "__all_done__"   # an unknown step name marks every step as done
    if [[ $CONFIGS_ONLY -eq 1 ]]; then at 6 3; out "${T}${B}${SYM_DONE} Your Noctalia configs are ready${R}"
    else at 6 3; out "${T}${B}${SYM_DONE} Your Noctalia desktop is ready${R}"; fi
    at 7 3; out "${X}${login}${R}"
    keyrow() {  # keyrow KEY LABEL KEY LABEL -> two aligned columns
        local a; a="$(pill "$1" "$BS") ${X}$2${R}"
        printf '%s%s%s' "$a" "$(rep " " $(( 34 - $(vlen "$a") )))" "$(pill "$3" "$BS") ${X}$4${R}"
    }
    # niri binds settings to Mod+Shift+Comma (Mod+Comma is taken there).
    local settings_key="Mod+,"
    [[ ${#COMPS[@]} -eq 1 && ${COMPS[0]} == niri ]] && settings_key="Mod+Shift+,"
    card 9 \
        "$(keyrow "Mod+Return" "terminal ($TERM_APP)" "Mod+Space" "launcher")" \
        "$(keyrow "Mod+S" "control center" "Mod+Q" "close window")" \
        "$(keyrow "$settings_key" "Noctalia settings" "Mod+1..9" "workspaces")"
    local row=16 w
    if [[ -s $WARN_FILE ]]; then
        at "$row" 3; out "${P}${B}! Notes${R}"; row=$((row + 1))
        while IFS= read -r w && (( row < 20 )); do
            at "$row" 5; out "${D}$(printf '%s' "$w" | cut -c1-$(( COLS - 8 )))${R}"; row=$((row + 1))
        done < "$WARN_FILE"
        row=$((row + 1))
    fi
    at "$row" 1
    if [[ $GREETER_ENABLED -eq 1 ]]; then
        footer "↑↓" "move" "enter" "select"
        menu "$row" reboot "Reboot now|start Noctalia Greeter|reboot" "Exit to the shell|reboot later yourself|exit" || ANSWER="exit"
        if [[ $ANSWER == reboot ]]; then ui_restore; as_root systemctl reboot; fi
    else
        press_continue "$row" "Exit" 0
    fi
}

# =====================================================================
#  main
# =====================================================================
# Another user's log from an earlier run may be in the way.
{ : > "$LOG"; } 2>/dev/null || LOG="$(mktemp /tmp/noctalia-install.XXXXXX.log)"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo "")"

if [[ $UNINSTALL -eq 1 ]]; then
    UI=plain
    do_uninstall
    exit 0
fi

check_comp_availability
init_ui
if [[ $UI == tui ]]; then tui_decisions; else plain_decisions; fi

if [[ $DRY_RUN -eq 1 ]]; then
    [[ $UI == tui ]] && { ui_restore; UI=plain; }
    print_plan
    exit 0
fi

INSTALL_STARTED=1
build_install_steps

if [[ $UI == tui ]]; then
    [[ $IS_ROOT -eq 0 && $CONFIGS_ONLY -eq 0 ]] && SUDO=(sudo -n)   # sudo must never prompt behind the UI
    trap '' INT                              # don't abort halfway through pacman
    set +e
    [[ $IS_ROOT -eq 0 && $CONFIGS_ONLY -eq 0 ]] && sudo_rule_open "$(id -un)"
    if command -v setsid >/dev/null && detached_sudo_ok; then
        steps_script > "$TMP_DIR/steps.sh"
        setsid -w bash "$TMP_DIR/steps.sh" </dev/null >>"$LOG" 2>&1 &
    else
        ( run_steps ) </dev/null >>"$LOG" 2>&1 &
    fi
    INSTALL_PID=$!
    render_install "$INSTALL_PID"
    wait "$INSTALL_PID"; rc=$?
    set -e
    trap - INT
    if [[ $rc -ne 0 ]]; then
        scr_failed
        ui_restore; UI=plain
        die "Installation failed. Full log: $LOG"
    fi
elif [[ ${NOCTALIA_TEST_DETACH:-0} -eq 1 ]]; then
    set +e
    steps_script > "$TMP_DIR/steps.sh"
    setsid -w bash "$TMP_DIR/steps.sh" </dev/null; rc=$?
    set -e
    [[ $rc -eq 0 ]] || die "Installation failed. Full log: $LOG"
else
    run_steps
fi

GREETER_ENABLED=0; [[ -f $TMP_DIR/greeter_enabled ]] && GREETER_ENABLED=1

if [[ $UI == tui ]]; then
    scr_done
    ui_restore; UI=plain
fi

echo
ok "All done."
echo "Compositors: $(comp_names)"
if [[ $GREETER_ENABLED -eq 1 ]]; then echo "Reboot: Noctalia Greeter appears. Pick a session and log in as $TARGET_USER."
elif [[ -n $CURRENT_DM ]]; then echo "Log out and pick $(comp_field "${COMPS[0]}" 2) in $CURRENT_DM."
else echo "Log in on a TTY as $TARGET_USER and run: $(comp_cmd "${COMPS[0]}")"; fi
[[ -s $WARN_FILE ]] && { echo; echo "Notes:"; sed 's/^/  • /' "$WARN_FILE"; }
echo "Log: $LOG"
