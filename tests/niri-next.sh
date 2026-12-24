#!/usr/bin/env bash
# Validate the niri configs against niri's unreleased main branch, so a
# change in the next niri release shows up here before it reaches users.
#
#   tests/niri-next.sh [NIRI_SRC]     (needs cargo, libinput and libxkbcommon; run as root)
#
# Checks the template and the config the installer writes (stubbed install
# with a few option combinations).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; REPO="$(cd "$HERE/.." && pwd)"
SRC="${1:-/tmp/niri-main}"

[[ -d $SRC/.git ]] || git clone -q --depth 1 https://github.com/YaLTeR/niri.git "$SRC"
echo "niri main: $(git -C "$SRC" log -1 --format='%h %cd' --date=short)"

# A tiny validator on top of niri's own config parser (no compositor build)
mkdir -p "$SRC/niri-config/examples"
cat > "$SRC/niri-config/examples/validate.rs" <<'EOF'
fn main() {
    let mut failed = false;
    for arg in std::env::args().skip(1) {
        match niri_config::Config::load(std::path::Path::new(&arg)).config {
            Ok(_) => println!("  ok   {arg}"),
            Err(e) => { println!("  FAIL {arg}\n{e:?}"); failed = true; }
        }
    }
    std::process::exit(failed as i32);
}
EOF
# Link against the runtime libraries when the -dev symlinks are missing
LIBS="$(mktemp -d)"
for l in input xkbcommon; do
    f="$(ldconfig -p | awk -v n="lib$l.so." '$1 ~ "^" n { print $NF; exit }')"
    [[ -n $f ]] && ln -sf "$f" "$LIBS/lib$l.so"
done
( cd "$SRC" && RUSTFLAGS="-L $LIBS" cargo build -q --release -p niri-config --example validate )
VALIDATE="$SRC/target/release/examples/validate"

# Write configs the way the installer does, with stubbed package managers
BIN="$(mktemp -d)"; install -m 755 "$REPO/tests/sim/stub" "$BIN/stub"
for t in pacman flatpak curl wget git makepkg systemctl systemd-tmpfiles niri sway scroll mango noctalia \
         noctalia-greeter noctalia-greeter-session noctalia-greeter-apply-appearance dbus-run-session gsettings \
         xdg-user-dirs-update fc-cache; do
    ln -sf "$BIN/stub" "$BIN/$t"
done
id tester &>/dev/null || useradd -m tester
OUT="$(mktemp -d)"; chmod 755 "$OUT"
DRM="$(mktemp -d)"; python3 "$REPO/tests/sim/make-drm.py" "$DRM"   # fake monitors: output blocks too
i=0
for opts in "--file-manager=thunar --layout=us,de --switch-key=ctrl-shift --caps=escape" \
            "--file-manager=luciole --terminal=foot --theme=tokyo-night" \
            "--file-manager=none --no-see-through --stock-bar"; do
    rm -rf /home/tester/.config
    # shellcheck disable=SC2086  # word-split the option list on purpose
    STUB_LOG=/dev/null NOCTALIA_OS_RELEASE="$REPO/tests/sim/os/arch" NOCTALIA_TEST_DRM="$DRM" \
        PATH="$BIN:$PATH" "$REPO/install.sh" --yes --no-tui --compositors=niri --user=tester \
        --no-greeter --no-services $opts >/dev/null 2>&1
    cp /home/tester/.config/niri/config.kdl "$OUT/installed-$((++i)).kdl"
done
"$REPO/install.sh" --uninstall --yes --user=tester >/dev/null 2>&1 || true

echo "Validating with niri main:"
"$VALIDATE" "$REPO/configs/niri/config.kdl" "$OUT"/installed-*.kdl
