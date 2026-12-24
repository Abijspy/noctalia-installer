#!/usr/bin/env bash
# Build a compositor from its unreleased main branch and validate our configs
# with it: the template and the configs the installer writes. A change that
# would break them then shows up here before that compositor's next release.
#
#   tests/upstream/main-branch.sh niri|hyprland|sway|scroll|mango|labwc|umbriel
#
# Runs as root in an Arch Linux container (archlinux:latest), where
# libraries are new enough to build each main branch. CI: upstream.yml.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$HERE/../.." && pwd)"
COMP="${1:?usage: $0 niri|hyprland|sway|scroll|mango|labwc|umbriel}"
WORK="${UPSTREAM_WORK:-/tmp/upstream}"; mkdir -p "$WORK"
JOBS="$(nproc)"; export MAKEFLAGS="-j$JOBS" CMAKE_BUILD_PARALLEL_LEVEL="$JOBS"

say() { printf '\n==> %s\n' "$*"; }
pkgs() { pacman -S --noconfirm --needed "$@" >/dev/null; }
clone() {  # clone URL DIR: shallow clone of the default branch, once
    [[ -d $2/.git ]] || git clone -q --depth 1 --recurse-submodules --shallow-submodules "$1" "$2"
    echo "    $(basename "$2"): $(git -C "$2" log -1 --format='%h %cd' --date=short)"
}
quiet() {  # quiet CMD…: run it, showing its output only if it fails
    local log; log="$(mktemp)"
    if ! "$@" >"$log" 2>&1; then tail -n 80 "$log"; echo "Failed: $*"; return 1; fi
}
meson_install() {  # meson_install DIR [meson options…]: build and install to /usr
    local d=$1; shift
    quiet meson setup "$d/build" "$d" --prefix=/usr --buildtype=release -Dwerror=false "$@"
    quiet ninja -C "$d/build"
    quiet ninja -C "$d/build" install
}
cmake_install() {  # cmake_install DIR [cmake options…]
    local d=$1; shift
    quiet cmake -S "$d" -B "$d/build" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_BUILD_TYPE=Release "$@"
    quiet cmake --build "$d/build"
    quiet cmake --install "$d/build"
}
# Compositors start a backend even just to read their config: the headless
# one needs no seat or GPU.
headless() { XDG_RUNTIME_DIR=/tmp WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 "$@"; }

say "Build $COMP from its main branch"
pacman -Syu --noconfirm --needed base-devel git meson ninja cmake python >/dev/null
WLROOTS_DEPS=(wayland wayland-protocols libdrm libinput libxkbcommon pixman mesa libdisplay-info libliftoff
              seatd xorg-xwayland libxcb xcb-util-wm xcb-util-errors xcb-util-renderutil lcms2 hwdata glslang vulkan-headers vulkan-icd-loader)
case $COMP in
    niri)
        pkgs rust libinput libxkbcommon
        clone https://github.com/YaLTeR/niri.git "$WORK/niri"
        # A tiny validator on top of niri's own config parser (no compositor build)
        mkdir -p "$WORK/niri/niri-config/examples"
        cat > "$WORK/niri/niri-config/examples/validate.rs" <<'EOF'
fn main() {
    let path = std::env::args().nth(1).expect("config path");
    if let Err(e) = niri_config::Config::load(std::path::Path::new(&path)).config {
        eprintln!("{e:?}");
        std::process::exit(1);
    }
}
EOF
        ( cd "$WORK/niri" && cargo build -q --release -p niri-config --example validate )
        validate() { "$WORK/niri/target/release/examples/validate" "$1"; }
        TEMPLATE=(configs/niri/config.kdl); INSTALLED=(niri/config.kdl) ;;
    sway|scroll)
        pkgs "${WLROOTS_DEPS[@]}" json-c pcre2 pango cairo gdk-pixbuf2 libevdev lua scdoc
        if [[ $COMP == sway ]]; then clone https://github.com/swaywm/sway.git "$WORK/sway"
        else clone https://github.com/dawsers/scroll.git "$WORK/scroll"; fi
        # Sway's main branch tracks wlroots' main branch: build it as a subproject
        # (Scroll ships its own wlroots there already)
        if [[ ! -e $WORK/$COMP/subprojects/wlroots/meson.build ]]; then
            mkdir -p "$WORK/$COMP/subprojects"
            clone https://gitlab.freedesktop.org/wlroots/wlroots.git "$WORK/$COMP/subprojects/wlroots"
        fi
        meson_install "$WORK/$COMP" -Dman-pages=disabled -Dwlroots:examples=false
        validate() { headless "$COMP" -C -c "$1"; }
        TEMPLATE=("configs/$COMP/config"); INSTALLED=("$COMP/config") ;;
    mango)
        pkgs "${WLROOTS_DEPS[@]}" wlroots0.20 pcre2 cjson pango cairo
        clone https://github.com/mangowm/mango.git "$WORK/mango"
        # The scenefx commit Mango's main branch is built against (its flake.lock)
        rev="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["nodes"]["scenefx"]["locked"]["rev"])' "$WORK/mango/flake.lock")"
        git init -q "$WORK/scenefx" && git -C "$WORK/scenefx" fetch -q --depth 1 https://github.com/wlrfx/scenefx.git "$rev" \
            && git -C "$WORK/scenefx" checkout -q FETCH_HEAD
        echo "    scenefx: ${rev:0:7} (pinned by Mango)"
        meson_install "$WORK/scenefx" -Dexamples=false
        meson_install "$WORK/mango"
        validate() { mango -p -c "$1"; }
        TEMPLATE=(configs/mango/config.conf); INSTALLED=(mango/config.conf) ;;
    labwc)
        pkgs "${WLROOTS_DEPS[@]}" wlroots0.20 libxml2 glib2 pango cairo librsvg libpng libsfdo xcb-util-wm ttf-dejavu
        clone https://github.com/labwc/labwc.git "$WORK/labwc"
        meson_install "$WORK/labwc" -Dman-pages=disabled
        # Labwc has no "check the config" mode: start it headless with the
        # config, stop it straight away, and fail on any error it logged
        # while reading rc.xml (config, action and keybind parsing).
        validate() {
            local log; log="$(mktemp)"
            headless timeout 8 labwc -V -C "$(dirname "$1")" >"$log" 2>&1 || true
            grep -q 'read config file .*rc\.xml' "$log" || { cat "$log"; echo "labwc didn't read rc.xml"; return 1; }
            if grep -E '\[ERROR\] \[(\.\./)?src/(config/|action)' "$log"; then return 1; fi
        }
        TEMPLATE=(configs/labwc/rc.xml); INSTALLED=(labwc/rc.xml) ;;
    umbriel)
        pkgs "${WLROOTS_DEPS[@]}" wlroots0.20 tomlplusplus nlohmann-json cairo pango libpng libei jemalloc xcb-util-wm
        clone https://github.com/noctalia-dev/umbriel.git "$WORK/umbriel"
        meson_install "$WORK/umbriel" -Dtests=disabled
        validate() {
            local out; out="$(umbriel config validate -c "$1" 2>&1)" || { echo "$out"; return 1; }
            # Warnings (unknown keys, deprecated options) count as failures too
            if grep -qi 'warning\|error' <<< "$out"; then echo "$out"; return 1; fi
        }
        TEMPLATE=(configs/umbriel/config.toml); INSTALLED=(umbriel/config.toml) ;;
    hyprland)
        pkgs "${WLROOTS_DEPS[@]}" pugixml tomlplusplus libzip librsvg cairo pango re2 muparser libjxl libwebp \
             libjpeg-turbo libpng file glaze lua iniparser sdbus-cpp libinput libxcursor xcb-util-image \
             xcb-util-renderutil libcanberra libei util-linux-libs glib2
        # Hyprland's main branch needs its own libraries' main branches
        clone https://github.com/hyprwm/hyprwayland-scanner.git "$WORK/hyprwayland-scanner"
        cmake_install "$WORK/hyprwayland-scanner"
        for lib in hyprutils hyprlang hyprcursor hyprgraphics hyprwire aquamarine; do
            clone "https://github.com/hyprwm/$lib.git" "$WORK/$lib"
            cmake_install "$WORK/$lib" -DBUILD_TESTING=OFF
        done
        clone https://github.com/hyprwm/hyprland-protocols.git "$WORK/hyprland-protocols"
        if [[ -f $WORK/hyprland-protocols/CMakeLists.txt ]]; then cmake_install "$WORK/hyprland-protocols"
        else meson_install "$WORK/hyprland-protocols"; fi
        for lib in hyprtoolkit hyprtoolkit-lua; do
            clone "https://github.com/hyprwm/$lib.git" "$WORK/$lib"
            cmake_install "$WORK/$lib" -DBUILD_TESTING=OFF
        done
        clone https://github.com/hyprwm/Hyprland.git "$WORK/Hyprland"
        cmake_install "$WORK/Hyprland" -DNO_TESTS=ON -DBUILD_TESTING=OFF
        # --verify-config exits non-zero when the config has any error
        validate() { headless Hyprland --i-am-really-stupid --verify-config -c "$1"; }
        TEMPLATE=(configs/hyprland/hyprland.lua); INSTALLED=(hypr/hyprland.lua) ;;
    *) echo "Unknown compositor: $COMP" >&2; exit 2 ;;
esac

say "Write configs the way the installer does (stubbed package managers)"
BIN="$(mktemp -d)"; install -m 755 "$REPO/tests/sim/stub" "$BIN/stub"
for t in pacman flatpak curl wget git makepkg systemctl systemd-tmpfiles niri sway scroll mango labwc umbriel \
         Hyprland hyprctl noctalia noctalia-greeter noctalia-greeter-session noctalia-greeter-apply-appearance \
         dbus-run-session gsettings xdg-user-dirs-update fc-cache; do
    ln -sf "$BIN/stub" "$BIN/$t"
done
id tester &>/dev/null || useradd -m tester
DRM="$(mktemp -d)"; python3 "$REPO/tests/sim/make-drm.py" "$DRM"   # fake monitors: output sections too
OUT="$(mktemp -d)"; chmod 755 "$OUT"
i=0
for opts in "--file-manager=thunar --layout=us,de --variant=intl, --switch-key=ctrl-shift --caps=escape" \
            "--file-manager=luciole --terminal=foot --theme=tokyo-night" \
            "--file-manager=none --no-see-through --stock-bar"; do
    i=$((i + 1)); rm -rf /home/tester/.config
    # shellcheck disable=SC2086  # word-split the option list on purpose
    STUB_LOG=/dev/null NOCTALIA_OS_RELEASE="$REPO/tests/sim/os/arch" NOCTALIA_TEST_DRM="$DRM" PATH="$BIN:$PATH" \
        "$REPO/install.sh" --yes --no-tui --compositors="$COMP" --user=tester --no-greeter --no-services $opts \
        >"$OUT/install-$i.log" 2>&1 || { cat "$OUT/install-$i.log"; exit 1; }
    for f in "${INSTALLED[@]}"; do
        mkdir -p "$OUT/$i/$(dirname "$f")"
        cp -a "/home/tester/.config/$(dirname "$f")/." "$OUT/$i/$(dirname "$f")/"
    done
done

say "Validate with $COMP main"
# First make sure the check catches a mistake at all: a copy of the
# template with one invalid setting must fail.
BROKEN="$(mktemp -d)/$(basename "${TEMPLATE[0]}")"; cp -a "$REPO/$(dirname "${TEMPLATE[0]}")/." "$(dirname "$BROKEN")/"
case $COMP in
    niri)          echo 'no-such-option-xyz' >> "$BROKEN" ;;
    sway|scroll)   echo 'no_such_command_xyz' >> "$BROKEN" ;;
    mango)         echo 'no_such_option_xyz=1' >> "$BROKEN" ;;
    labwc)         sed -i '0,/<keyboard>/s//<keyboard><keybind key="W-NoSuchKeyXyz"><action name="Close"\/><\/keybind>/' "$BROKEN" ;;
    umbriel)       printf '\n[no_such_section_xyz]\nkey = 1\n' >> "$BROKEN" ;;
    hyprland)      echo 'this is not lua' >> "$BROKEN" ;;
esac
if validate "$BROKEN" >/dev/null 2>&1; then echo "  FAIL the $COMP check accepted a broken config"; exit 1; fi
echo "  ok   a broken config is caught"
fail=0
check() { if validate "$1"; then echo "  ok   $2"; else echo "  FAIL $2"; fail=1; fi; }
for f in "${TEMPLATE[@]}"; do check "$REPO/$f" "$f"; done
for n in $(seq 1 "$i"); do
    for f in "${INSTALLED[@]}"; do check "$OUT/$n/$f" "installed config $n: ~/.config/$f"; done
done
exit "$fail"
