# noctalia-installer

Ready-made configs and an installer for the [Noctalia v5](https://docs.noctalia.dev/noctalia/) shell, on every compositor Noctalia supports (**niri, Hyprland, Sway, Scroll, Mango, Labwc, Umbriel and KDE Plasma**) and every distribution Noctalia packages for (**Arch, Fedora, openSUSE, Debian/Ubuntu, Void, Alpine Edge, Chimera, Gentoo and Solus**). The installer uses Noctalia's own colors, and on Arch it can install the **yay** or **paru** AUR helper.

![The installer's welcome screen](docs/screenshots/welcome.png)

[![Checks](https://github.com/Abijspy/noctalia-installer/actions/workflows/checks.yml/badge.svg)](https://github.com/Abijspy/noctalia-installer/actions/workflows/checks.yml)

## Quick install

Works on a **fresh minimal install**, straight from the TTY and even as root:

```bash
curl -fsSL https://raw.githubusercontent.com/Abijspy/noctalia-installer/v1.2.2/install.sh | bash
```

This runs a tagged release, and the configs it downloads come from the same release, so a change on `main` can't break your install halfway. To see what it would do first, add `-s -- --dry-run` after `bash`.

Or from a clone:

```bash
git clone --branch v1.2.2 https://github.com/Abijspy/noctalia-installer.git
cd noctalia-installer
./install.sh --dry-run   # optional: list every package and file, change nothing
./install.sh
```

Changed your mind? `./install.sh --uninstall` puts your old configs and login screen back (see [Undoing the install](#undoing-the-install)).

## The installer

The installer is a full-screen terminal UI written in plain bash, so it needs nothing extra on a minimal install. It uses the colors of Noctalia's built-in palette (the softer one from Noctalia 5.6): midnight-blue surface, pale yellow primary, lavender secondary and mint accents. On a bare Linux console it temporarily switches the console to the Noctalia palette and uses symbols the console font can draw. The original palette comes back when the installer exits.

| | |
|---|---|
| ![Choosing compositors](docs/screenshots/desktop.png) | ![Choosing an AUR helper](docs/screenshots/aur.png) |
| **Desktop:** pick one or more compositors | **AUR helper:** paru, yay, an installed one, or none |
| ![Choosing extras](docs/screenshots/components.png) | ![Choosing a browser](docs/screenshots/browser.png) |
| **Extras:** greeter, type-to-launch, polkit agent, apps | **Apps:** terminal, file manager and browser, including privacy browsers |
| ![Review screen](docs/screenshots/review.png) | ![Installing](docs/screenshots/installing.png) |
| **Review:** nothing changes until you choose *Install now* | **Install:** live steps, progress bar and the latest log lines |

![Finished screen](docs/screenshots/done.png)

On a minimal install, straight from the TTY:

![The installer on the Linux console](docs/screenshots/tty.png)

On other distributions, compositors your distribution doesn't package are greyed out, with the reason:

![Compositor list on Void Linux](docs/screenshots/distro.png)

<sub>Screenshots are rendered from a test run, so the install log shows placeholder package names.</sub>

**Controls**

| Key | Action |
|---|---|
| `↑` / `↓` | Move between options (`Home` / `End` jump to the first / last) |
| `Enter` | Continue (picks the highlighted option) |
| `Space` | Tick or untick an item on the Desktop and Extras screens |
| `Backspace` or `←` | Go back to the previous page. In a text field, Backspace deletes first and goes back once the field is empty |
| `Esc` | Quit the installer. Nothing changes before you choose *Install now* |

**Screens**

1. **Welcome:** shows whether it found a laptop and an existing login manager.
2. **User:** only when run as root. Pick an existing user or create a new one. A new user is added to `wheel`, and `sudo` is installed and enabled for that group.
3. **Desktop:** choose one or more compositors. Press Enter to take the highlighted one, or tick several with Space first. Each one gets its own config, and with Noctalia Greeter you pick between them at login.
4. **Extras:** Noctalia Greeter, the [bar preset](#noctalia-bar-preset), [wallpapers](#wallpapers) (then pick the default one), overview type-to-launch, Noctalia's polkit agent, file manager and browser, the lid-close lock (laptops only, and only with niri, Sway or Scroll), [desktop services](#desktop-services-and-nvidia) and, when an NVIDIA driver is loaded, the [NVIDIA tweaks](#desktop-services-and-nvidia). Then the **AUR helper**:
   - keep yay or paru if one is already installed, install **paru** or **yay**, or skip it;
   - Scroll is only in the AUR, so it needs a helper.

   Then the **colour theme** (see [Themes and app looks](#themes-and-app-looks)) and the **finishing touches**: dark app theme, blur behind apps, fonts, standard folders, profile picture, DT's wallpaper collection and Flathub.
5. **Apps:**
   - terminal: alacritty, kitty, foot, ghostty or wezterm;
   - file manager: Luciole (the default where its stable package exists), 10 other graphical and 5 terminal file managers, or none (see [File managers](#file-managers));
   - browser: Firefox, LibreWolf, Brave, Mullvad Browser, Tor Browser, Ungoogled Chromium, Zen Browser, Chromium or none (see [Browsers](#browsers)).

   The keybinds in every config are updated to match.
6. **Hardware:**
   - **keyboard layout**, e.g. `us` or `us,de`;
   - **keyboard options:** a layout variant (`intl`, `dvorak`…), the key that switches layouts (Alt+Shift, Ctrl+Shift, Caps Lock, Right Alt or Menu), and what Caps Lock does (Escape, Ctrl or swapped with Escape);
   - **displays:** each connected display with its native resolution, highest refresh rate and a suggested scale (see [Displays](#displays)). This page is skipped when no display is detected.
7. **Review:** if gdm, sddm or lightdm is active, it first asks whether to replace it with greetd. Then you can install, go back and change your choices, or quit.
8. **Install:** each step is shown as it runs, with a progress bar and the latest log lines. Keys are ignored during this step so it can't be stopped halfway.
9. **Done:** the main keybinds, any notes, and an offer to reboot.

If something fails, the installer shows the last lines of the log. The full log is at `/tmp/noctalia-niri-install.log`.

## Distributions

The installer reads `/etc/os-release`, adds Noctalia's repository the way [Noctalia's install guide](https://docs.noctalia.dev/noctalia/getting-started/installation/) describes, and installs everything with your distribution's package manager.

| Distribution | Package manager | Noctalia comes from | Noctalia Greeter |
|---|---|---|---|
| Arch Linux and derivatives (CachyOS, EndeavourOS, Manjaro…) | `pacman` (+ yay/paru for the AUR) | `[extra]` | yes |
| Fedora 44+ | `dnf` | Fedora; Terra for the greeter and Umbriel | yes |
| openSUSE Tumbleweed, Slowroll, Leap 16 | `zypper` | openSUSE; OBS `home:neifua:Noctalia` for Umbriel | Tumbleweed / Slowroll |
| Debian 13, Debian sid, Ubuntu 26.04 / 26.10 and derivatives | `apt` | Noctalia's APT repository (amd64 / arm64) | yes |
| Void Linux | `xbps` | UniversalRepository | — |
| Alpine Edge | `apk` | UniversalRepository | — |
| Chimera Linux | `apk` | Chimera's user repository | — |
| Gentoo | `emerge` | GURU overlay | — |
| Solus | `eopkg` | Solus | — |
| NixOS, Guix, anything else | — | **configs only** | — |

- **Package checks:** before installing, each package is looked up with your package manager.
  - A compositor your distribution doesn't package can't be picked.
  - A missing optional package (a font, a portal) is skipped and listed at the end.
  - If Noctalia or a chosen compositor can't be found, the installer stops before installing anything.
- **Configs only:** on NixOS, Guix, other distributions, and releases Noctalia doesn't package for (e.g. Debian 12, Fedora 43, Alpine stable), the installer writes the compositor and Noctalia configs and tells you what to install yourself.
- **Only on Arch:** the AUR (Scroll, yay/paru) and the `pacman -Syu` system upgrade.
- **Greeter and lid lock:** these need systemd. The greeter is offered only where it's packaged.
- **Run as root on doas-only systems:** when there's no sudo (common on Alpine and Chimera), run the installer as root, e.g. `doas ./install.sh`.

## Compositors

| Compositor | Package (Arch) | Config written | Start from a TTY |
|---|---|---|---|
| niri | `niri` | `~/.config/niri/config.kdl` | `niri-session` |
| Hyprland | `hyprland` | `~/.config/hypr/hyprland.lua` | `start-hyprland` |
| Sway | `sway` | `~/.config/sway/config` | `sway` |
| Scroll | `sway-scroll` (AUR) | `~/.config/scroll/config` | `scroll` |
| Mango | `mangowm` | `~/.config/mango/config.conf` | `mango` |
| Labwc | `labwc` | `~/.config/labwc/rc.xml`, `autostart`, `environment` | `labwc` |
| Umbriel | `umbriel xdg-desktop-portal-umbriel` | `~/.config/umbriel/config.toml` | `start-umbriel` |
| KDE Plasma | `plasma-desktop` | `~/.config/autostart/noctalia.desktop` | `startplasma-wayland` |

Every config starts Noctalia, includes the Noctalia settings from its [compositor page](https://docs.noctalia.dev/noctalia/compositor-settings/niri/), and shares the same main keys where the compositor allows it:

| Keys | Action |
|---|---|
| `Mod+Space` | Noctalia launcher |
| `Mod+S` | Control center |
| `Mod+,` (`Mod+Shift+,` on niri) | Noctalia settings |
| `Mod+Return` or `Mod+T` / `Mod+E` / `Mod+B` | Terminal / file manager / browser |
| `Mod+Q` | Close window |
| `Mod+1`…`9`, `Mod+Shift+1`…`9` | Go to / move to workspace |
| Volume and brightness keys | Noctalia's volume and brightness controls |

Every config is built from the niri one, so all compositors share the same look and keys as far as each one can:

- **Same look:** 12px gaps, 20px rounded corners, a 2px Rosé Pine border (`#c4a7e7` focused, `#26233a` unfocused) and a soft shadow.
- **Same blur:** windows and Noctalia's bar, panels, notifications, OSD, dock and window switcher are blurred wherever the compositor can blur.
- **Noctalia settings opens full size:** maximized, not fullscreen, so the bar stays visible and the window keeps its blur.
- **Same input:** keyboard repeat 300 ms / 40 per second, numlock on, tap-to-click and natural scrolling on touchpads, flat mouse acceleration, focus follows the mouse.
- **Same keys:** see the table below.

| Keys | Does |
| --- | --- |
| `Super+Space` / `Super+D` | Noctalia launcher |
| `Super+S` | Control center |
| `Super+Shift+,` | Noctalia settings |
| `Alt+Tab` | Window switcher |
| `Super+Return` or `Super+T` / `Super+E` / `Super+B` | Terminal / file manager / browser |
| `Super+Q` | Close window |
| `Super+F` / `Super+Shift+F` | Maximize / fullscreen |
| `Super+V` | Toggle floating |
| `Super+←↓↑→` or `Super+H/J/K/L` | Focus |
| `Super+Ctrl+` direction | Move window |
| `Super+Shift+←/→` | Focus monitor (add `Ctrl` to move the window there) |
| `Super+1…9` / `Super+Ctrl+1…9` | Go to / move to workspace |
| `Super+U` / `Super+I` (or `Page Down/Up`) | Next / previous workspace |
| `Super+-` / `Super+=` | Narrower / wider (add `Shift` for height) |
| `Print` / `Ctrl+Print` / `Alt+Print` / `Shift+Print` | Noctalia screenshot: region / screen / window / annotate |
| `Super+Shift+P` | Monitors off |
| `Super+Shift+E` | Quit |

What's different on each one:

- **niri:** the reference config. Blur everywhere, including the focused window (`draw-border-with-background false`, so the focus ring doesn't paint over the blur), and a blurred overview wallpaper. Noctalia settings opens as a maximized column. Needs niri 26.04 or newer for `background-effect` / `blur`.
- **Hyprland:** uses Hyprland's Lua config (`hyprland.lua`, Hyprland 0.55+), the format Noctalia documents. Window blur (xray off, as in niri) plus layer blur for every Noctalia surface; Noctalia settings opens maximized. `Super+W` groups windows (tabs), `Super+R` flips the split. Hyprland has no overview, so `Super+O` does nothing. An existing `hyprland.conf` is moved aside to a dated backup.
- **Sway:** plain Sway can't blur or round corners, so you get the gaps, colours, rules and keys. Noctalia settings opens as a large centred floating window. If the installed Sway is **SwayFX**, the installer adds blur (windows and Noctalia's surfaces), 20px corners and shadows.
- **Scroll:** its own config, using Scroll's niri-like scrolling layout (half-width columns, `Super+R` cycles 1/3, 1/2, 2/3), rounded corners and shadows. Noctalia settings opens as a full-width column, like niri. `Super+O` is Scroll's overview. Scroll has no blur.
- **Mango:** scroller (niri-style) layout, window blur and layer blur (bar, panels, notifications), shadows and rounded corners. Noctalia settings opens as a large centred floating window, since Mango has no open-maximized rule. The config uses Mango 0.18's option names; on an older Mango the installer translates them back.
- **Labwc:** a stacking compositor, so no tiling keys, and no blur. You get the gaps, 20px corners, drop shadows, input settings, nine workspaces and the keys above that apply; Labwc's default keybinds stay. Noctalia settings opens maximized. Noctalia's line is appended to an existing `autostart` instead of replacing it.
- **Umbriel:** scrolling layout with the full niri key scheme (its config replaces Umbriel's built-in keys), blur on windows and every Noctalia surface, Noctalia settings opening maximized, `Super+O` overview.
- **KDE Plasma:** Noctalia is started through Plasma's autostart. The installer turns on KWin's blur effect and adds a KWin window rule that opens Noctalia settings maximized. Noctalia has no screenshots, clipboard history or night light on Plasma, and Plasma keeps its own shortcuts; set Noctalia shortcuts (`noctalia msg …`) in System Settings.

## Noctalia bar preset

Instead of Noctalia's stock bar, the installer writes [`configs/noctalia/20-bar.toml`](configs/noctalia/20-bar.toml) to `~/.config/noctalia/` (untick it under Extras, or use `--stock-bar`, to keep the stock bar):

- **Floating:** `margin_edge = 8` and `margin_ends = 12` lift it off the screen edge, with `radius = 16` corners.
- **Blurred:** `background_opacity = 0.7` makes it see-through, and `compositor_blur = true` blurs what's behind it on compositors that support it (niri, Hyprland, Mango, Umbriel).
- **Glass panels:** `[shell.panel] transparency_mode = "glass"` makes the launcher, control center and other panels see-through too, so the same blur shows behind them. Noctalia's default, `"solid"`, hides the blur completely.
- **Capsules:** `capsule = true` puts a rounded capsule behind each widget.
- **Above fullscreen apps when you need it** (Noctalia 5.6 and newer): `layer = "auto"` keeps the bar on the Top layer and moves it up to Overlay while a panel you opened from it is showing. On older Noctalia the line stays commented out, because they'd warn about it.
- **Widgets:**

  | Start | Center | End |
  |---|---|---|
  | launcher, workspaces, active window, media | clock (`Thu 12 Nov  16:41`, full date on hover) | tray, privacy, notifications, network, bluetooth, volume, brightness, battery (with %), control center, session |

The installer checks the result with `noctalia config validate`. Change anything you like in the file. Settings you change in Noctalia's Settings window are saved to `~/.local/state/noctalia/settings.toml`, which loads after this file and wins for the same setting.

## Wallpapers

Six original 4K wallpapers in Noctalia's palette replace Noctalia's default wallpaper:

![The six bundled wallpapers](docs/screenshots/wallpapers.jpg)

- **Install:** the installer copies all of them to `~/Pictures/Wallpapers/` (the folder Noctalia's wallpaper picker browses) and writes `~/.config/noctalia/30-wallpaper.toml`, setting `[wallpaper] directory` and `[wallpaper.default] path` to the one you pick.
- **Choosing:** pick the starting wallpaper in the installer or with `--wallpaper=moonrise|aurora|dunes|waves|nebula|orbit`. `--wallpaper=none` (or unticking it under Extras) keeps Noctalia's own.
- **Changing later:** use Noctalia's wallpaper panel. A wallpaper picked there is saved to `~/.local/state/noctalia/settings.toml` and takes precedence over the config file.
- **Licence:** the wallpapers are generated for this project by [`tools/gen-wallpapers.py`](tools/gen-wallpapers.py), so you can regenerate or tweak them.

### Extra wallpapers: DT's collection

Tick *DT's wallpapers* under *Finishing touches*, or use `--dt-wallpapers`, to also get [Derek Taylor's wallpaper collection](https://gitlab.com/dwt1/wallpapers), hundreds of images he has collected over the years. It's off by default because it's a large download.

- The installer downloads the collection straight from DT's GitLab repository while installing (it isn't shipped in this repo) and keeps only the images, in `~/Pictures/Wallpapers/dt-wallpapers/`. Noctalia's wallpaper picker shows them alongside the bundled six, and random wallpaper changes include them.
- If the download fails, the install carries on with a note; you can get the collection later from the same link.
- `--uninstall` removes the folder.
- The images belong to their respective creators; DT collected them, and this installer only fetches them for you. Check the original sources before using any of them beyond your own desktop.

## File managers

Mod+E opens the file manager you pick. Terminal file managers open inside the terminal you chose (e.g. `kitty yazi`, `alacritty -e ranger`).

**[Luciole](https://noctalia.dev/luciole)**, the Noctalia team's own file manager, is the default wherever its stable 1.0 release is packaged. It's a native Wayland app with tabs, split view, Miller columns and fast previews, and its colours follow your Noctalia theme (the installer turns on Noctalia's `luciole` template). The installer also adds `gvfs`, `xdg-terminal-exec` and `ffmpegthumbnailer`, for the trash and remote folders, "open terminal here" and video thumbnails.

| Distribution | Luciole from | Default? |
| --- | --- | --- |
| Arch | `luciole` in [extra] | yes |
| Debian, Ubuntu | Noctalia's APT repository (added anyway for Noctalia) | yes |
| openSUSE | the Noctalia OBS repository (added when Luciole is picked) | yes |
| Void | UniversalRepository (added anyway for Noctalia) | yes |
| Fedora | `luciole-nightly` from Terra (added when Luciole is picked) | no: Nautilus, since only nightly builds exist |
| Alpine, Chimera, Gentoo, Solus | not packaged | no: Nautilus |

Luciole also becomes the **Open/Save file picker** for other apps, through xdg-desktop-portal. Umbriel's portal picks it automatically. For niri, Hyprland, Sway, Scroll, Mango and Labwc, the installer writes `~/.config/xdg-desktop-portal/<desktop>-portals.conf`: a copy of your system's portal settings for that compositor (or its usual defaults) with one added line, `org.freedesktop.impl.portal.FileChooser=luciole;` followed by whatever handled file dialogs before, so those still work if Luciole isn't running. It takes effect from your next login. KDE Plasma keeps its own file dialogs.

| Graphical | | Terminal | |
|---|---|---|---|
| Luciole | Noctalia's own, native Wayland | | |
| Nautilus | GNOME Files | Yazi | fast, image previews |
| Dolphin | KDE, tabs and split view | ranger | vim keys |
| Thunar | Xfce, lightweight | lf | minimal |
| Nemo | Cinnamon, dual pane | nnn | tiny and fast |
| Caja | MATE, classic | Midnight Commander | twin panel |
| PCManFM / PCManFM-Qt | LXDE / LXQt, very light | | |
| COSMIC Files | COSMIC, written in Rust | | |
| Krusader | twin panel for power users | | |
| Double Commander | Total Commander-like | | |

Each one is looked up in your distribution's repositories, including the distro-specific name (e.g. `Thunar` on Fedora; `doublecmd-qt6` / `doublecmd-qt` / `doublecmd-gtk` for Double Commander). File managers that aren't packaged for your distribution are greyed out. The list scrolls on an 80×24 console.

![File manager screen](docs/screenshots/filemanager.png)

## Browsers

Firefox and Chromium plus privacy-focused browsers. Each one comes from the first source available:

1. your distribution's repositories;
2. on Arch, the AUR, if you have yay/paru or chose to install one;
3. otherwise [Flathub](https://flathub.org) (installs `flatpak` and adds the Flathub remote).

The browser screen shows which source will be used, and Mod+B launches whatever was installed.

| Browser | Arch | Flathub |
|---|---|---|
| Firefox | `firefox` | `org.mozilla.firefox` |
| LibreWolf | `librewolf-bin` (AUR) | `io.gitlab.librewolf-community` |
| Brave | `brave-bin` (AUR) | `com.brave.Browser` |
| Mullvad Browser | `mullvad-browser-bin` (AUR) | `net.mullvad.MullvadBrowser` (community build) |
| Tor Browser | `torbrowser-launcher` | `org.torproject.torbrowser-launcher` |
| Ungoogled Chromium | `ungoogled-chromium-bin` (AUR) | `io.github.ungoogled_software.ungoogled_chromium` |
| Zen Browser | `zen-browser-bin` (AUR) | `app.zen_browser.zen` |
| Chromium | `chromium` | `org.chromium.Chromium` |

- **Other distributions:** the installer looks for a package named like the browser (e.g. `librewolf`, `brave-browser`, `torbrowser-launcher`) and falls back to Flathub when it isn't there.
- **Vendor preferences:** Brave recommends its native package over the Flatpak.
- **Mullvad's Flatpak** is a community wrapper, not made by Mullvad.

## What gets installed

- `noctalia` (v5), portals, PipeWire, `playerctl`, `brightnessctl`, fonts, and the packages for each compositor you pick, under your distribution's package names. On Arch this runs a full `pacman -Syu`.
- On Arch with an AUR helper, yay or paru is built from source from the AUR as your user, the standard way:
  ```bash
  sudo pacman -S --needed git base-devel
  git clone https://aur.archlinux.org/yay.git    # or paru.git
  cd yay && makepkg -si
  ```
  `makepkg -s` pulls in the build tools (Go for yay, Rust for paru). AUR packages (Scroll, AUR browsers) are then installed through the helper, also as your user.
  - If building yay or paru fails, the installer tries the prebuilt `yay-bin` or `paru-bin`. If that fails too, AUR packages are skipped with a warning and the rest of the install (configs included) still finishes; an AUR browser then comes from Flathub when you turned that on.
- **One password prompt:** you type your password once at the start. Because makepkg, yay and paru call `sudo` themselves, and nothing can answer a prompt behind the installer screen, the installer adds a temporary rule, `/etc/sudoers.d/99-noctalia-installer-tmp`, that lets your user (or the target user, when run as root) use `sudo` without a password. It's checked with `visudo` first and removed when the installer finishes, exits or is interrupted; a rule left by a killed run is removed at the next start.
- A config for each compositor you picked (see the table above). Any existing file is backed up first.
- `~/.config/noctalia/10-installer.toml`, which turns on overview type-to-launch for niri and Umbriel and Noctalia's built-in polkit agent (the only agent installed, so it handles every password dialog), and `40-theme.toml` with the [colour theme](#themes-and-app-looks).
- If you choose the greeter: `noctalia-greeter` (which pulls in `greetd`) and `polkit`. The installer sets `command` in `[default_session]` of `/etc/greetd/config.toml`, keeps the greeter account your distribution's greetd already uses (or sets `greeter` if there is none), and leaves the rest of the file unchanged. On Debian and Ubuntu the greeter package configures greetd itself, so the file isn't touched:
  ```toml
  [default_session]
  command = "/usr/bin/noctalia-greeter-session"
  user = "greeter"
  ```
  It then runs `noctalia-greeter-apply-appearance --setup-system` and enables `greetd`. Your old login manager is disabled but not stopped, so your current session keeps running. The switch happens when you reboot.
- **The login screen matches your desktop:** the greeter starts in the same [colour theme](#themes-and-app-looks) and default wallpaper you picked.
  - The installer sets `scheme` (and `[appearance.wallpaper]`, pointing at a copy in `/var/lib/noctalia-greeter/`) in the greeter's own `sync.toml`. That file is backed up first, and a scheme you pick on the login screen still wins.
  - With **From your wallpaper**, the greeter starts on Noctalia's palette and gets your wallpaper's colours at the first sync.
  - To keep it in step later, the installer turns on Noctalia's `auto_sync` (`[shell.greeter_sync]` in `10-installer.toml`). Noctalia then syncs the theme, wallpaper, font and monitor layout to the greeter whenever they change.
  - So that each sync doesn't ask for your password, it runs `noctalia-greeter passwordless-sync enable <you>`. This Polkit rule only covers the greeter's appearance sync. `--uninstall` removes it. Greeters older than 1.5 don't support this: `auto_sync` stays off, and you sync with **Settings → Lock Screen → Sync Greeter**.

## Themes and app looks

Pick a colour theme in the installer, or with `--theme=`: Rosé Pine (the default, matching the configs), Catppuccin, Tokyo Night, Gruvbox, Nord, Dracula, Kanagawa, Ayu, Eldritch, Noctalia, or **from your wallpaper**. The installer writes `~/.config/noctalia/40-theme.toml`, which sets the theme and turns on Noctalia's built-in templates for:

- **each compositor you picked:** window borders and other colours follow the theme. Noctalia adds one include line to the compositor's config for this;
- **GTK 3/4 and Qt apps**, with the app theme on;
- **your terminal** (Alacritty, Kitty, Foot, Ghostty or WezTerm);
- **KDE Plasma's colour scheme**, when Plasma is picked.

With *from your wallpaper*, all of it changes whenever you pick a new wallpaper. You can change the theme any time in Noctalia's settings.

**App theme** (on by default, `--no-app-theme` to skip):

- installs the `adw-gtk3` GTK theme, falling back to its upstream release when your distribution doesn't package it; Papirus icons; the Adwaita cursor; and `qt6ct`;
- sets the dark preference, icons, cursor and font for GTK apps (through `gsettings` and `settings.ini`);
- points Qt apps at `qt6ct` (`QT_QPA_PLATFORMTHEME=qt6ct` in each compositor's config), with the colours Noctalia writes.

**Fonts** (`--no-fonts` to skip): Inter for the interface and JetBrains Mono Nerd Font for terminals, set as the system's `sans-serif` and `monospace` in `~/.config/fontconfig/conf.d/60-noctalia-fonts.conf`. Noctalia 5.6 and newer use your GTK font (`font-name`) for the shell when `[shell] font_family` is left empty. The installer doesn't set `font_family`, so the shell uses Inter too. Where the Nerd Font isn't packaged, it's downloaded from the Nerd Fonts release into `~/.local/share/fonts`.

**Folders** (`--no-user-dirs` to skip): `xdg-user-dirs` creates Documents, Downloads, Music, Pictures, Videos and the rest, in your language.

**Blur behind apps** (`--no-see-through` to skip): the terminal and file manager you pick get a slightly see-through background, so the compositor's frosted-glass blur shows behind them.
- **Terminal** (and Luciole): the installer writes a background opacity of 0.85 into its own config, so text stays sharp. For example `background_opacity 0.85` in `kitty.conf`, or `[window] opacity` in `alacritty.toml`. Alacritty, Kitty and Ghostty also ask KDE Plasma to blur behind them. This only happens when the terminal has no config yet; an existing one is never edited.
- **Other graphical file managers:** a window rule sets them to 90% opacity in niri, Hyprland, Mango and Umbriel.
- **Sway, Scroll and Labwc** don't blur behind windows, so on those alone everything stays opaque.

**Profile picture** (`--no-avatar` to skip): Noctalia's owl becomes your avatar in Noctalia's launcher and Control Center and on the Noctalia Greeter login screen. It's set through AccountsService (`/var/lib/AccountsService/icons/<user>`), which Noctalia reads when no `avatar_path` is set, and as `~/.face` for other apps. Without AccountsService, `avatar_path` points at `~/.face`. A picture you already have is kept, and you can change it any time in Noctalia's settings. The image is the Noctalia logo (MIT, © noctalia-dev) on a dark background, in `configs/avatar/noctalia.png`.

**Flathub** (`--flathub`, off by default): installs Flatpak and adds Flathub for the whole system, plus the adw-gtk3 theme for Flatpak apps.

## Displays

The installer reads each connected display's name, native resolution and size from the kernel (`/sys/class/drm`), and the refresh rates from its EDID. It suggests a scale from the pixel density; a laptop panel gets a little less, since it sits closer to your eyes. You can take the suggestions, pick one scale for all displays, or leave displays alone (`--scale=auto|1|1.25|1.5|1.75|2|none`).

Each config then gets one block per display:

| Compositor | What's written |
| --- | --- |
| niri | `output "eDP-1" { mode "2560x1600"; scale 1.5 }` (niri picks the highest refresh rate) |
| Hyprland | `hl.monitor({ output = "eDP-1", mode = "2560x1600@165.000", position = "auto", scale = 1.5 })`, or `preferred` when the EDID lists no refresh rate |
| Sway, Scroll | `output eDP-1 mode 2560x1600 scale 1.5` (Sway picks the highest refresh rate) |
| Mango | `monitor_rule=name:^eDP-1$,width:2560,height:1600,refresh:1000,scale:1.5` (the nearest mode to 1000 Hz is the highest) |
| Umbriel | `[output.eDP-1]` with `mode = "2560x1600@1000"` and `scale = 1.5` |
| Labwc | `wlr-randr` lines in `autostart` |
| KDE Plasma | nothing: Plasma's own display settings handle it |

Positions are left to each compositor, which places displays side by side. Displays plugged in later get the compositor's defaults.

## Desktop services and NVIDIA

Noctalia's network, Bluetooth and power widgets need system services that a minimal install doesn't run. On Arch, Fedora, openSUSE, Debian and Ubuntu the installer installs and enables, for the next boot:

- **NetworkManager**, unless another network tool is already enabled (systemd-networkd, ConnMan, netctl, wicked);
- **Bluetooth** (`bluez`), when the machine has a Bluetooth adapter;
- **power-profiles-daemon** on laptops, unless TLP, auto-cpufreq or tuned is enabled.

Services that are already enabled are left alone. Untick *Desktop services* or use `--no-services` to skip all of this.

When NVIDIA's own driver is loaded (not nouveau), the installer also:

- turns on kernel modesetting (`/etc/modprobe.d/90-noctalia-nvidia.conf`), which Wayland compositors need, unless it's already on. Rebuild your initramfs and reboot afterwards; the installer tells you the command;
- with niri, adds the application profile from niri's NVIDIA page that stops the driver holding on to video memory (`/etc/nvidia/nvidia-application-profiles-rc.d/50-noctalia-niri-vram.json`).

Untick *NVIDIA tweaks* or use `--no-nvidia-fix` to skip them. If an NVIDIA card is found without NVIDIA's driver, the installer only adds a note.

## Undoing the install

Every run keeps a record in `~/.local/state/noctalia-installer/manifest`. `./install.sh --uninstall` reads it and:

- puts back each config file as it was before the first install (or removes it, if it didn't exist), and moves `hyprland.conf` back;
- restores `/etc/greetd/config.toml`, disables greetd if the installer enabled it, and re-enables your old login manager;
- disables the services the installer enabled, removes the lid and NVIDIA files, and undoes the KDE blur and window rule;
- removes the bundled wallpapers, the theme, font and app-theme files, and fonts or themes it downloaded, and sets the GTK settings back.

Packages stay installed; it prints the list so you can remove them yourself. Files that Noctalia's theme templates wrote (such as `~/.config/niri/noctalia.kdl` and the import in `gtk.css`) stay too; turn the templates off in Noctalia's settings first if you want those gone. It shows everything before changing anything and asks to confirm (`--yes` skips the question). Run it as the same user, or as root with `--user=NAME`. Installs made before v1.0.0 have no record and can't be undone this way.

## Options

| Flag | Effect |
|---|---|
| `--no-tui` | Plain text prompts instead of menus |
| `--yes` | No prompts at all, use defaults and flags |
| `--compositors=…` | Comma-separated: `niri` `hyprland` `sway` `scroll` `mango` `labwc` `umbriel` `kde` (default `niri`) |
| `--aur-helper=…` | Arch only: `auto` (keep an installed one, else paru when needed), `paru`, `yay`, `none` |
| `--user=NAME` | User to set up when run as root |
| `--terminal=…` | `alacritty` `kitty` `foot` `ghostty` `wezterm` |
| `--file-manager=…` | `luciole` (default where its stable package exists) `nautilus` (default elsewhere) `dolphin` `thunar` `nemo` `caja` `pcmanfm` `pcmanfm-qt` `cosmic-files` `krusader` `doublecmd` `yazi` `ranger` `lf` `nnn` `mc` `none` |
| `--browser=…` | `firefox` `librewolf` `brave` `mullvad` `tor` `ungoogled` `zen` `chromium` `none` |
| `--layout=…` | Keyboard layout(s), e.g. `us,de` |
| `--no-apps` | Skip the file manager and browser (a terminal is always installed) |
| `--no-greeter` | Skip Noctalia Greeter and greetd |
| `--lid-fix` | Lock the screen before suspend when the lid closes (niri, Sway, Scroll) |
| `--stock-bar` | Keep Noctalia's default bar instead of the bar preset |
| `--wallpaper=…` | `moonrise` `aurora` `dunes` `waves` `nebula` `orbit`, or `none` for Noctalia's own |
| `--theme=…` | `rose-pine` `catppuccin` `tokyo-night` `gruvbox` `nord` `dracula` `kanagawa` `ayu` `eldritch` `noctalia`, or `wallpaper` |
| `--no-app-theme` | Leave GTK/Qt apps, icons and the cursor alone |
| `--no-fonts` | Don't install Inter and JetBrains Mono Nerd Font |
| `--no-user-dirs` | Don't create Documents, Downloads, … |
| `--flathub` | Install Flatpak and add Flathub |
| `--no-avatar` | Don't use Noctalia's owl as your profile picture |
| `--no-see-through` | Keep the terminal and file manager opaque (no blur behind them) |
| `--dt-wallpapers` | Also download Derek Taylor's wallpaper collection (large) into `~/Pictures/Wallpapers/dt-wallpapers` |
| `--scale=…` | `auto` (per display), `1` `1.25` `1.5` `1.75` `2`, or `none` to leave displays alone |
| `--variant=…` | Keyboard layout variant(s), comma separated like `--layout`, e.g. `intl` or `intl,` |
| `--switch-key=…` | Key that switches layouts: `alt-shift` (default) `ctrl-shift` `caps` `ralt` `menu` |
| `--caps=…` | Caps Lock: `normal` (default) `escape` `ctrl` `swap` |
| `--no-services` | Don't enable NetworkManager, Bluetooth or power profiles |
| `--no-nvidia-fix` | Don't apply the NVIDIA tweaks |
| `--dry-run` | Go through the choices, then list every package, file and system change, and stop. Needs no root |
| `--uninstall` | Undo what the installer changed (see [Undoing the install](#undoing-the-install)) |
| `--version` | Print the installer version |

Set `NOCTALIA_INSTALLER_REF=main` to make a downloaded installer fetch configs from `main` instead of its own release.

Example of a fully unattended install as root:

```bash
./install.sh --yes --user=me --compositors=niri,hyprland,scroll --aur-helper=paru --terminal=kitty
```

> If the greeter doesn't appear after you reboot, switch to a TTY (`Ctrl+Alt+F2`) and run `systemctl status greetd`.

## Manual install

Copy the config for your compositor from `configs/`, for example niri:

```bash
mkdir -p ~/.config/niri
cp configs/niri/config.kdl ~/.config/niri/config.kdl
niri validate
```

The configs launch `alacritty`, `nautilus` and `firefox` and use the `us` keyboard layout; change those lines to suit you.

On SwayFX, also append `configs/sway/swayfx-effects` to `~/.config/sway/config` for blur, corners and shadows. Scroll has its own config in `configs/scroll/config`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md): how the configs fit together, the tests, and how releases are cut.
