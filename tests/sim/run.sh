#!/usr/bin/env bash
# End-to-end runs of install.sh against stubbed package managers and
# fake os-release files. Needs root (it creates test users and edits
# /etc/greetd). Run on a throwaway machine or CI runner:
#   sudo tests/sim/run.sh
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
[[ $EUID -eq 0 ]] || { echo "Run as root (sudo $0)"; exit 1; }

# Open to the test user: AUR helpers are "built" (linked here) as that user.
BIN="$(mktemp -d)"; LOGF="$(mktemp)"; chmod 777 "$BIN"; chmod 666 "$LOGF"
install -m 755 "$HERE/stub" "$BIN/stub"
for t in pacman dnf zypper apt-get apt-cache dpkg xbps-install xbps-query apk emerge emaint eselect portageq eopkg \
         flatpak curl wget git makepkg systemctl systemd-tmpfiles niri sway scroll mango noctalia \
         noctalia-greeter noctalia-greeter-session noctalia-greeter-apply-appearance dbus-run-session gsettings xdg-user-dirs-update fc-cache; do
    ln -sf "$BIN/stub" "$BIN/$t"
done
export STUB_BIN="$BIN" STUB_LOG="$LOGF" STUB_REPO="$HERE/repo.txt"

FAKEDRM="$(mktemp -d)"; python3 "$HERE/make-drm.py" "$FAKEDRM"

for u in tester greeter _greetd; do id "$u" &>/dev/null || useradd -m "$u"; done
TH="$(getent passwd tester | cut -d: -f6)"

PASS=0; FAIL=0
ok()   { PASS=$((PASS + 1)); echo "  ok   $*"; }
bad()  {
    FAIL=$((FAIL + 1)); echo "  FAIL $*"
    [[ -n ${OUT:-} ]] && tail -n 8 <<< "$OUT" | sed 's/^/       | /'
}
check() { local d=$1; shift; if "$@"; then ok "$d"; else bad "$d"; fi; }

reset() {
    rm -rf "$TH/.config" "$TH/.local/state/noctalia-installer" "$TH/Pictures/Wallpapers" "$TH/.face"
    rm -f "$BIN/paru" "$BIN/yay" /etc/modprobe.d/90-noctalia-nvidia.conf \
          /etc/nvidia/nvidia-application-profiles-rc.d/50-noctalia-niri-vram.json \
          /etc/systemd/logind.conf.d/10-noctalia-lid.conf
    rm -rf /var/lib/noctalia-greeter
    mkdir -p /etc/greetd
    printf '[terminal]\nvt = 1\n\n[default_session]\ncommand = "agreety --cmd /bin/sh"\nuser = "_greetd"\n' > /etc/greetd/config.toml
    : > "$LOGF"
}
run() {  # run OS [args...] -> $OUT, $RC
    local os=$1; shift
    OUT="$(NOCTALIA_OS_RELEASE="$HERE/os/$os" NOCTALIA_TEST_DRM="${DRM:-/nonexistent}" PATH="$BIN:$PATH" \
           "$REPO/install.sh" --user=tester "$@" 2>&1 \
           | sed 's/\x1b\[[0-9;]*m//g')"
    RC=$?
}
no_errors() { ! grep -q '✗' <<< "$OUT"; }
called()    { grep -qF -- "$1" "$LOGF"; }

echo "== Arch, every compositor, every extra"
reset
NOCTALIA_TEST_LAPTOP=1 NOCTALIA_TEST_BT=1 NOCTALIA_TEST_NVIDIA=1 DRM="$FAKEDRM" \
    run arch --yes --no-tui --compositors=niri,hyprland,sway,scroll,mango,labwc,umbriel,kde \
        --aur-helper=paru --terminal=kitty --file-manager=thunar --browser=librewolf --layout=de,us --lid-fix \
        --variant=nodeadkeys, --switch-key=ctrl-shift --caps=escape --theme=tokyo-night --flathub
check "finishes without errors" no_errors
for f in niri/config.kdl hypr/hyprland.lua sway/config scroll/config mango/config.conf labwc/rc.xml \
         umbriel/config.toml autostart/noctalia.desktop noctalia/10-installer.toml noctalia/20-bar.toml noctalia/30-wallpaper.toml; do
    check "wrote $f" test -s "$TH/.config/$f"
done
check "keyboard layout applied" grep -q 'layout "de,us"' "$TH/.config/niri/config.kdl"
check "Print uses Noctalia's screenshot" grep -q 'Print       { spawn "noctalia" "msg" "screenshot-region"; }' "$TH/.config/niri/config.kdl"
check "temporary sudo rule removed" test ! -e /etc/sudoers.d/99-noctalia-installer-tmp
check "keyboard variant applied" grep -q 'kb_variant = "nodeadkeys,"' "$TH/.config/hypr/hyprland.lua"
check "keyboard options applied" grep -q 'xkb_options "grp:ctrl_shift_toggle,caps:escape"' "$TH/.config/sway/config"
check "labwc keyboard options" grep -qx 'XKB_DEFAULT_OPTIONS=grp:ctrl_shift_toggle,caps:escape' "$TH/.config/labwc/environment"
check "niri display scale" bash -c "grep -A2 'output \"eDP-1\"' '$TH/.config/niri/config.kdl' | grep 'scale 1.5' >/dev/null"
check "hyprland highest refresh" grep -q 'mode = "1920x1080@144.001"' "$TH/.config/hypr/hyprland.lua"
check "mango monitor rule" grep -q 'monitor_rule=name:^eDP-1\$,width:2560,height:1600,refresh:1000,scale:1.5' "$TH/.config/mango/config.conf"
check "umbriel output" grep -q '^\[output.DP-2\]' "$TH/.config/umbriel/config.toml"
check "umbriel output mode uses the real refresh rate" bash -c "grep -A1 '^\[output.DP-2\]' '$TH/.config/umbriel/config.toml' | grep -Eq '^mode = \"[0-9]+x[0-9]+(@[0-9]+\.[0-9]{3})?\"$' && ! grep -q '@1000' '$TH/.config/umbriel/config.toml'"
check "Noctalia panels are glass, so the blur shows" python3 -c "import tomllib,sys;assert tomllib.load(open(sys.argv[1],'rb'))['shell']['panel']['transparency_mode']=='glass'" "$TH/.config/noctalia/20-bar.toml"
check "Umbriel and its portal from [extra]" bash -c "grep '^\\[pacman\\] -Syu' '$LOGF' | grep -qw umbriel && grep '^\\[pacman\\] -Syu' '$LOGF' | grep -qw xdg-desktop-portal-umbriel && ! grep -v '^\\[pacman\\] -Qq' '$LOGF' | grep -q umbriel-git"
check "labwc wlr-randr" grep -q 'wlr-randr --output eDP-1 --scale 1.5' "$TH/.config/labwc/autostart"
check "theme file" grep -q 'builtin = "Tokyo-Night"' "$TH/.config/noctalia/40-theme.toml"
check "theme templates" grep -q '"niri", "hyprland".*"gtk3", "gtk4", "qt", "kitty"' "$TH/.config/noctalia/40-theme.toml"
check "bar uses layer auto on Noctalia 5.6" grep -qx 'layer = "auto"' "$TH/.config/noctalia/20-bar.toml"
check "qt6ct config" test -s "$TH/.config/qt6ct/qt6ct.conf"
check "gtk settings" grep -q 'gtk-application-prefer-dark-theme=1' "$TH/.config/gtk-3.0/settings.ini"
check "fontconfig" test -s "$TH/.config/fontconfig/conf.d/60-noctalia-fonts.conf"
check "flathub added" called '[flatpak] remote-add --if-not-exists flathub'
check "dark preference set" called "[gsettings] set org.gnome.desktop.interface color-scheme 'prefer-dark'"
check "configs pass the Umbriel/Noctalia TOML parse" python3 -c "import tomllib,sys;[tomllib.load(open(f,'rb')) for f in sys.argv[1:]]" \
    "$TH/.config/umbriel/config.toml" "$TH/.config/noctalia/40-theme.toml"
check "terminal applied" grep -q 'kitty' "$TH/.config/hypr/hyprland.lua"
check "Super+T opens the terminal (niri)" grep -q 'Mod+T .*spawn "kitty"' "$TH/.config/niri/config.kdl"
check "Super+T opens the terminal (sway)" grep -q 'bindsym $mod+t exec $env kitty' "$TH/.config/sway/config"
check "Super+T opens the terminal (labwc)" grep -q 'key="W-t".*kitty' "$TH/.config/labwc/rc.xml"
check "kitty gets a see-through background" grep -q '^background_opacity 0.85' "$TH/.config/kitty/kitty.conf"
check "niri: see-through file manager" grep -qF 'match app-id=r#"^(thunar|Thunar)$"#; opacity 0.9;' "$TH/.config/niri/config.kdl"
check "hyprland: see-through file manager" grep -qF 'class = "^(thunar|Thunar)$" }, opacity = "0.9 0.9"' "$TH/.config/hypr/hyprland.lua"
check "mango: see-through file manager" grep -qF 'focused_opacity:0.9,unfocused_opacity:0.9,app_id:^(thunar|Thunar)$' "$TH/.config/mango/config.conf"
check "umbriel: see-through file manager" python3 -c "import tomllib,sys;r=tomllib.load(open(sys.argv[1],'rb'))['window_rule'];assert any(x.get('match',{}).get('app_id')=='^(thunar|Thunar)\$' and x.get('opacity')==0.9 for x in r)" "$TH/.config/umbriel/config.toml"
check "no placeholders left" bash -c "! grep -rq '@FM_APP_ID@\|# @fm' '$TH/.config'"
check "greetd points at the greeter" grep -q 'noctalia-greeter-session' /etc/greetd/config.toml
G=/var/lib/noctalia-greeter
check "greeter gets the same theme" grep -qx 'scheme = "Tokyo-Night"' $G/sync.toml
check "greeter keeps its own sync state" grep -qx 'last = "niri"' $G/sync.toml
check "greeter gets the wallpaper" cmp -s $G/wallpaper-installer.jpg "$REPO/configs/wallpapers/noctalia-$(grep -o 'noctalia-[a-z]*\.jpg' "$TH/.config/noctalia/30-wallpaper.toml" | sed 's/noctalia-//;s/\.jpg//').jpg"
check "greeter sync.toml parses" python3 -c "import tomllib,sys;d=tomllib.load(open(sys.argv[1],'rb'));assert d['appearance']['wallpaper']['path'].endswith('wallpaper-installer.jpg')" $G/sync.toml
check "greeter files owned by its user" test "$(stat -c %U $G/sync.toml $G/wallpaper-installer.jpg | sort -u)" = _greetd
check "passwordless greeter sync enabled" called '[noctalia-greeter] passwordless-sync enable tester'
check "Noctalia auto-syncs the greeter" python3 -c "import tomllib,sys;assert tomllib.load(open(sys.argv[1],'rb'))['shell']['greeter_sync']['auto_sync']" "$TH/.config/noctalia/10-installer.toml"
check "NetworkManager enabled" called '[systemctl] enable NetworkManager.service'
check "bluetooth enabled" called '[systemctl] enable bluetooth.service'
check "power profiles enabled" called '[systemctl] enable power-profiles-daemon.service'
check "NVIDIA modeset file" test -s /etc/modprobe.d/90-noctalia-nvidia.conf
check "niri VRAM profile" test -s /etc/nvidia/nvidia-application-profiles-rc.d/50-noctalia-niri-vram.json
M="$TH/.local/state/noctalia-installer/manifest"
check "install record written" test -s "$M"
check "record owned by the user" test "$(stat -c %U "$M")" = tester

echo "== Uninstall undoes it"
: > "$LOGF"
run arch --uninstall --yes
check "finishes without errors" no_errors
check "configs removed" test ! -e "$TH/.config/niri/config.kdl"
check "theme file removed" test ! -e "$TH/.config/noctalia/40-theme.toml"
check "app theme files removed" test ! -e "$TH/.config/qt6ct/qt6ct.conf"
check "gsettings set back" called "[gsettings] set org.gnome.desktop.interface color-scheme 'stub-old'"
check "wallpapers removed" test ! -e "$TH/Pictures/Wallpapers/noctalia-moonrise.jpg"
check "greetd config restored" grep -q 'agreety' /etc/greetd/config.toml
check "greeter sync state restored" bash -c "! grep -q scheme /var/lib/noctalia-greeter/sync.toml && grep -q 'last = \"niri\"' /var/lib/noctalia-greeter/sync.toml"
check "greeter wallpaper removed" test ! -e /var/lib/noctalia-greeter/wallpaper-installer.jpg
check "passwordless greeter sync removed" called '[noctalia-greeter] passwordless-sync disable tester'
check "NVIDIA files removed" test ! -e /etc/modprobe.d/90-noctalia-nvidia.conf
check "lid file removed" test ! -e /etc/systemd/logind.conf.d/10-noctalia-lid.conf
check "services disabled" called '[systemctl] disable bluetooth.service'
check "record retired" test ! -e "$M"

echo "== Uninstall restores a config that existed before"
reset
mkdir -p "$TH/.config/niri"; echo "// MINE" > "$TH/.config/niri/config.kdl"; chown -R tester: "$TH/.config"
run arch --yes --no-tui --compositors=niri --no-greeter --no-services
check "installed over it" grep -q 'noctalia' "$TH/.config/niri/config.kdl"
check "Luciole is the default file manager on Arch" grep -qE '^\[pacman\] -Syu .* luciole( |$)' "$LOGF"
check "Luciole comes from the repositories, not the AUR" bash -c "! grep -v '^\[pacman\] -Qq' '$LOGF' | grep -q luciole-git"
check "Noctalia's owl is the profile picture" cmp -s "$TH/.face" "$REPO/configs/avatar/noctalia.png"
check "Mod+E opens Luciole" grep -q 'spawn "luciole"' "$TH/.config/niri/config.kdl"
check "Luciole is the file picker on niri" grep -q '^org.freedesktop.impl.portal.FileChooser=luciole;gnome;gtk;' "$TH/.config/xdg-desktop-portal/niri-portals.conf"
check "Luciole follows the theme" grep -q '"luciole"\]' "$TH/.config/noctalia/40-theme.toml"
run arch --yes --no-tui --compositors=niri --no-greeter --no-services          # a second run backs up our own file
run arch --uninstall --yes
check "original is back after two installs" grep -qx '// MINE' "$TH/.config/niri/config.kdl"
check "portal file removed" test ! -e "$TH/.config/xdg-desktop-portal/niri-portals.conf"

echo "== Noctalia 5.5 doesn't get 5.6-only settings"
reset
STUB_NOCTALIA_VERSION=5.5.0 run arch --yes --no-tui --compositors=niri --no-greeter --no-services
check "finishes without errors" no_errors
check "bar layer stays commented out" grep -qx '#layer = "auto"' "$TH/.config/noctalia/20-bar.toml"

echo "== Without the app theme, Qt isn't pointed at qt6ct"
reset
run arch --yes --no-tui --compositors=niri,sway --no-greeter --no-services --no-app-theme --no-fonts --scale=none
check "no qt6ct in niri" bash -c "! grep -q QT_QPA_PLATFORMTHEME '$TH/.config/niri/config.kdl'"
check "sway env is empty" grep -qx 'set \$env env' "$TH/.config/sway/config"
check "no display blocks" bash -c "! grep -q '^output ' '$TH/.config/niri/config.kdl'"
check "templates without gtk/qt" bash -c "! grep -q gtk3 '$TH/.config/noctalia/40-theme.toml'"
run arch --uninstall --yes

echo "== Blur behind apps: Luciole, an existing terminal config, and turned off"
reset
mkdir -p "$TH/.config/alacritty"; echo '# mine' > "$TH/.config/alacritty/alacritty.toml"; chown -R tester: "$TH/.config"
run arch --yes --no-tui --compositors=niri,sway --file-manager=luciole --no-greeter --no-services
check "Luciole gets a see-through background" grep -q '^background_opacity = 0.85' "$TH/.config/luciole/config.toml"
check "Luciole config is valid TOML" python3 -c "import tomllib,sys;tomllib.load(open(sys.argv[1],'rb'))" "$TH/.config/luciole/config.toml"
check "your terminal config is kept" test "$(cat "$TH/.config/alacritty/alacritty.toml")" = "# mine"
check "no window rule for Luciole" bash -c "! grep -q 'see-through\|opacity 0.9' '$TH/.config/niri/config.kdl'"
run arch --uninstall --yes
check "Luciole config removed again" test ! -e "$TH/.config/luciole/config.toml"
reset
run arch --yes --no-tui --compositors=niri,umbriel --terminal=foot --file-manager=nautilus --no-greeter --no-services --no-see-through
check "no see-through terminal" test ! -e "$TH/.config/foot/foot.ini"
check "no file manager opacity rule" bash -c "! grep -rq 'Nautilus.*opacity\|@FM_APP_ID@\|# @fm' '$TH/.config/niri' '$TH/.config/umbriel'"
check "configs still parse" python3 -c "import tomllib,sys;tomllib.load(open(sys.argv[1],'rb'))" "$TH/.config/umbriel/config.toml"
run arch --uninstall --yes
reset
run arch --yes --no-tui --compositors=sway --terminal=foot --no-greeter --no-services
check "Sway only: terminal stays opaque" test ! -e "$TH/.config/foot/foot.ini"
run arch --uninstall --yes

echo "== Wallpaper theme, older greeter without passwordless sync"
reset
STUB_NO_PWLESS=1 run arch --yes --no-tui --compositors=niri --theme=wallpaper --no-services
check "finishes" grep -q 'Done\|ready' <<< "$OUT"
check "greeter starts on Noctalia's palette" grep -qx 'scheme = "Noctalia"' /var/lib/noctalia-greeter/sync.toml
check "says how to sync by hand" grep -q 'Sync Greeter' <<< "$OUT"
check "no auto_sync without passwordless sync" bash -c "! grep -q greeter_sync '$TH/.config/noctalia/10-installer.toml'"
run arch --uninstall --yes

echo "== A failing AUR helper build doesn't stop the install"
reset
STUB_FAIL_MAKEPKG=1 run arch --yes --no-tui --compositors=niri,scroll,umbriel --aur-helper=yay --no-greeter --no-services
check "carries on to the end" grep -q 'Done\|ready' <<< "$OUT"
check "tried yay, then yay-bin" bash -c "grep -qF 'aur.archlinux.org/yay.git' '$LOGF' && grep -qF 'aur.archlinux.org/yay-bin.git' '$LOGF'"
check "warns about the AUR" grep -q "Couldn't build yay" <<< "$OUT"
check "still writes the Umbriel config" test -s "$TH/.config/umbriel/config.toml"
check "temporary sudo rule removed" test ! -e /etc/sudoers.d/99-noctalia-installer-tmp
run arch --uninstall --yes

echo "== An umbriel-git you already have stays"
reset
STUB_HAVE_PKGS="umbriel-git xdg-desktop-portal-umbriel-git" run arch --yes --no-tui --compositors=umbriel --no-greeter --no-services
check "finishes" grep -q 'Done\|ready' <<< "$OUT"
check "keeps umbriel-git" grep -q 'Keeping umbriel-git (installed)' <<< "$OUT"
check "doesn't ask pacman for umbriel" bash -c "! grep -E '\[pacman\] -Syu.* (umbriel|xdg-desktop-portal-umbriel)( |$)' '$LOGF'"
run arch --uninstall --yes

echo "== Install steps run with no terminal (the TUI's way), so nothing can wait for Enter"
reset
rm -f /tmp/sim-tty-probe
script -qec "env NOCTALIA_TEST_DETACH=1 STUB_TTY_PROBE=/tmp/sim-tty-probe NOCTALIA_OS_RELEASE=$HERE/os/arch NOCTALIA_TEST_DRM=/nonexistent PATH=$BIN:$PATH $REPO/install.sh --yes --no-tui --compositors=niri --user=tester --no-greeter --no-services" /dev/null > /tmp/sim-detach.out 2>&1 || true
check "finishes" grep -q 'All done' /tmp/sim-detach.out
check "fonts step ran without a terminal" grep -qx 'not a tty' /tmp/sim-tty-probe
run arch --uninstall --yes

echo "== DT's wallpapers (optional download)"
reset
DTA="$(mktemp -d)"; mkdir -p "$DTA/wallpapers-master/sub"
printf 'img' > "$DTA/wallpapers-master/0001.jpg"; printf 'img' > "$DTA/wallpapers-master/0002.PNG"
echo readme > "$DTA/wallpapers-master/README.md"; echo x > "$DTA/wallpapers-master/sub/notes.txt"
tar -czf "$DTA/dt.tar.gz" -C "$DTA" wallpapers-master
STUB_DT_ARCHIVE="$DTA/dt.tar.gz" run arch --yes --no-tui --compositors=niri --no-greeter --no-services --dt-wallpapers
DTD="$TH/Pictures/Wallpapers/dt-wallpapers"
check "downloaded from DT's GitLab" called 'gitlab.com/dwt1/wallpapers/-/archive/master/wallpapers-master.tar.gz'
check "images extracted" test -f "$DTD/0001.jpg" -a -f "$DTD/0002.PNG"
check "only images kept" bash -c "[[ ! -e '$DTD/README.md' && ! -e '$DTD/sub' ]]"
check "owned by the user" test "$(stat -c %U "$DTD/0001.jpg")" = tester
run arch --uninstall --yes
check "removed by --uninstall" test ! -e "$DTD"
rm -rf "$DTA"

echo "== A profile picture you already have stays"
reset
echo mine > "$TH/.face"; chown tester: "$TH/.face"
run arch --yes --no-tui --compositors=niri --no-greeter --no-services
check "keeps ~/.face" grep -qx mine "$TH/.face"
check "says so" grep -q 'Keeping your profile picture' <<< "$OUT"
rm -f "$TH/.face"

echo "== Dry run changes nothing"
reset
run arch --dry-run --yes --no-tui --compositors=niri,hyprland
check "exits cleanly" test "$RC" -eq 0
check "prints the plan" grep -q 'nothing has been changed' <<< "$OUT"
check "lists the niri config" grep -q 'niri/config.kdl' <<< "$OUT"
check "lists the theme" grep -q 'colour theme: Rose Pine' <<< "$OUT"
check "installs nothing" bash -c "! grep -qF '[pacman] -Syu' '$LOGF'"
check "writes nothing" test ! -e "$TH/.config/niri/config.kdl"

echo "== Every distribution"
# Gentoo looks packages up in the ebuild tree; give it a minimal fake one.
FAKE_PORTAGE=0
if [[ ! -d /var/db/repos ]]; then
    FAKE_PORTAGE=1
    for a in gui-apps/noctalia gui-wm/niri x11-terms/alacritty; do
        mkdir -p "/var/db/repos/gentoo/$a"; touch "/var/db/repos/gentoo/$a/${a#*/}-1.ebuild"
    done
fi
for os in fedora tumbleweed trixie resolute alpine chimera gentoo solus void nixos; do
    reset
    extra=("--compositors=niri,sway,labwc")
    # The stub repository only has niri there, and no file manager.
    [[ $os == gentoo || $os == void ]] && extra=("--compositors=niri" "--file-manager=none")
    run "$os" --yes --no-tui "${extra[@]}"
    check "$os: no errors" no_errors
    check "$os: niri config" test -s "$TH/.config/niri/config.kdl"
    [[ $os == fedora ]] && check "fedora: Nautilus (Luciole only has nightly builds)" grep -q 'spawn "nautilus"' "$TH/.config/niri/config.kdl"
    [[ $os == trixie || $os == tumbleweed ]] && check "$os: Luciole from Noctalia's repository" grep -q 'spawn "luciole"' "$TH/.config/niri/config.kdl"
done

[[ $FAKE_PORTAGE -eq 1 ]] && rm -rf /var/db/repos
[[ -n ${KEEP:-} ]] && { echo "$OUT" > /tmp/sim-last.txt; }
reset; rm -rf "$BIN" "$LOGF" "$FAKEDRM"
echo
echo "$PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
