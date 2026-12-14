# caelestia-ryoku

[Caelestia shell](https://github.com/caelestia-dots/shell) running on **Ryoku OS**, as a native Ryoku bar style.

Caelestia's real bar, dashboard, launcher, session menu, notification sidebar and Nexus settings app, adapted to Ryoku's own services. Ryoku keeps doing the things it already owns: colours/theme (Matugen), wallpaper, weather, notification popups, the system tray and session actions. One script installs everything.

## Why not just install Caelestia?

Upstream Caelestia needs `quickshell-git`, while Ryoku depends on the tagged `quickshell` release. They can't be installed side by side, and replacing Ryoku's shell breaks the desktop. This project vendors Caelestia's QML into a **Ryoku bar style** that runs inside Ryoku's own shell, and builds only Caelestia's C++ plugin (which works with the tagged Quickshell).

## Install

On a Ryoku OS machine, logged into the Ryoku desktop:

```sh
git clone https://github.com/khamsakamal48/caelestia-ryoku.git
cd caelestia-ryoku
./install.sh
```

It asks for your sudo password once. Re-running it is safe: use it to update, or to repair after a Ryoku/Qt update.

## What the installer does

1. **Packages**
   - Repo: `cmake ninja base-devel git patch qt6-shadertools qt6-imageformats aubio libpipewire libqalculate ddcutil brightnessctl lm_sensors networkmanager power-profiles-daemon swappy fish ttf-material-symbols-variable ttf-cascadia-code-nerd`
   - AUR (via `yay`, bootstrapped if missing): `qt6-m3shapes-git libcava ttf-rubik-vf openvpn3` (`openvpn3` backs the utilities panel's VPN toggle)
   - Google Sans Flex, downloaded from google/fonts into `~/.local/share/fonts` (its AUR package points at a file Google renamed)
2. **Caelestia C++ plugin**: clones `caelestia-dots/shell` at the pinned commit the QML was vendored from, builds it with `-DENABLE_MODULES=plugin`, and installs it to `/usr/lib/qt6/qml/Caelestia`. It rebuilds automatically on re-run when Qt has been updated.
3. **Controls (Super+Escape)**: patches Ryoku's Controls window (a `user_edits` fork of `Sidebar.qml`, regenerated from the shipped file) to stay hidden under this bar style, because Caelestia draws Controls itself; and removes the quick-settings forks older versions of this installer made.
4. **Keybinds**: leaves `SUPER + Space` as Ryoku's own launcher (Spotlight; rebind it in Ryoku Hub > Keybinds) and clears the rebind older versions made, then adds a marked block to `~/.config/hypr/user.lua`:

   | Keys | Action |
   |---|---|
   | `SUPER + G` | Notification sidebar |
   | `SUPER + I` | Nexus (Caelestia settings) |
   | `SUPER + SHIFT + B` | Take a movement break now |
   | `SUPER + Escape` | Ryoku Controls (stays Ryoku's own bind) |

   Plus a float + centre window rule for the Nexus window.
5. **Caelestia settings**: copies starter `~/.config/caelestia/shell.json` and `ai-usage.json` only if you don't have them.
6. **Bar style**: runs `caelestia-bar.py install`, which copies the style to `~/.local/share/caelestia-ryoku/`, registers it as a built-in in a `user_edits` fork of Ryoku's `BarProducts.qml` (so Ryostore's catalog refresh can't drop it), runs `ryoku materialize`, reloads the shell and selects the style.
7. **KAMAL wordmark**: runs `wordmark/install.sh`, which swaps Ryoku's pixel `RYOKU` wordmark for `KAMAL` in the same style:
   - **Shell reload**: imports `wordmark/kamal-reload.webp` (the logo with Ryoku's light sweep at 60 fps, centred on a transparent 1920x1080 canvas so it draws at the same size as Ryoku's) with `ryoku-hub reload-cover import` and sets it as the reload cover (Ryoku Hub > Desktop > General > Reload cover).
   - **Boot splash / disk-unlock screen**: copies Ryoku's Plymouth theme to `ryoku-kamal` with `wordmark/kamal-logo.png` as its logo, makes it the default theme, and rebuilds the boot image with `limine-mkinitcpio`. Skipped when nothing changed.

   Regenerate the images with `python3 -I wordmark/gen.py`; undo with `wordmark/install.sh --uninstall`.
8. **Fastfetch emblem**: runs `fastfetch/install.sh`, which turns your account picture (`~/.face`) into a smooth black-and-white portrait with the theme's primary colour tinting it (strongest in the mid-tones), the background dimmed so your face leads, and corners rounded like your windows (`fastfetch/portrait.py`; `corners.py` turns Hyprland's `decoration:rounding` and `rounding_power` into the emblem's scale using kitty's cell width). It saves it as `~/Pictures/ryoemblems/kamal.png` and sets it as a 32x16 emblem with `ryoku-hub fastfetch save`; it also appears as **KAMAL** in Ryoku Hub > Fastfetch > Emblem. It is lightly pixelated (144 blocks across) and animated: every ~8 s a soft band of light sweeps across it, like the KAMAL reload cover. Fastfetch's own image logo shows one frame and Ryoku resets the logo type, so `renderer.sh` is hooked in with Ryoku's `// ryoku:renderer caelestia-ryoku/emblem` line in the Fastfetch config and runs Fastfetch with `--logo-type kitty-icat`, which lets kitty play the frames; with any other emblem picked in the Hub it draws as Ryoku would. While the hook is set the Hub locks the readout rows (emblem and colours stay editable); `ANIMATE=0` (or `BLOCKS=0` for smooth) switches back. A user path unit, `kamal-emblem.path`, re-runs `refresh.sh` whenever Ryoku rewrites kitty's theme or `~/.face` changes, so the tint follows the wallpaper. Other looks: `STYLE=pixel` (dithered grey pixels) or `STYLE=photo` (the photo's own colours), and `BACKGROUND=dissolve` (faded edges) or `BACKGROUND=cut` (you cut out of the background). The dimming and cut-out use the MODNet portrait-matting model (Apache-2.0, 25 MB, pinned and checksummed), run by onnxruntime from a private venv in `~/.cache/caelestia-ryoku`; nothing is installed system-wide and the portrait is never committed. It also keeps the readout clear of the emblem when a window is split: kitty re-wraps long lines onto the next row (under the emblem) when Hyprland shrinks a window after Fastfetch has printed, so CPU and GPU show just their names and PKGS a short count, keeping every line within a half-screen window (the longest ends at column ~84); Fastfetch's `disableLinewrap` cuts lines at the edge in anything narrower. Undo with `fastfetch/install.sh --uninstall`.

## Features and changes from upstream Caelestia

- **Bar, border and popouts**: Caelestia's bar with its blob border and panels (workspaces, active window, tray, status icons, clock, popouts for audio/network/bluetooth/battery).
- **Dashboard**: media (with lyrics), performance, weather, calendar, plus a new **AI usage** tab (Claude Code plan limits and daily tokens, fed by Ryoku's `ryoku-ai-usage` collector; toggle it in Nexus > Panels > Dashboard).
- **Lyrics for browser/YouTube tracks**: when Caelestia's lookup fails on messy metadata (channel name as artist, full video title), a cleaned-title LRCLIB search finds the synced lyrics; matches are cached in `~/.local/state/caelestia/lyrics_match.json`.
- **Launcher**: Caelestia's launcher with apps, calculator and actions. Wallpaper, scheme and variant pickers are removed (Ryoku owns those); session actions go through Ryoku; "Settings" opens Nexus.
- **Controls**: Ryoku's own Controls content (unchanged), hosted as a Caelestia drawer: centred on the right border, rounded and melting out of it like the dashboard. Opens on `SUPER + Escape`; Escape or a click outside closes it, and it swaps with the notification sidebar.
- **Volume and brightness panel**: Caelestia's OSD (volume, microphone, brightness sliders) at the middle of the right edge. It slides in whenever volume, mute or brightness changes (keyboard keys included) and hides after `osd.hideDelay` in `~/.config/caelestia/shell.json`; hovering the right edge's middle also opens it and keeps it open. Ryoku's own OSD is hidden under this style.
- **Session menu**: logout/shutdown/reboot go through Ryoku's session daemon; hibernate stays Caelestia's.
- **Notification sidebar**: mirrors Ryoku's notification server (no second server); Do Not Disturb is Ryoku's. Popups are drawn by Caelestia (`NotifPopups.qml`, wallpaper-driven colours) from Ryoku's popup list; Ryoku itself stops drawing its own banners and OSD while the `caelestia` style is active.
- **Utilities panel**: hover the bottom-right corner (or open the notification sidebar) for keep awake, screen recording and quick toggles. Quick toggles add light/dark, night light, power profile, touchpad, airplane mode and VPN (needs `openvpn3`, which the installer adds; import your profile once with `openvpn3 config-import --config <file>.ovpn --name <name> --persistent`, then point a provider at it under `utilities.vpn` in `~/.config/caelestia/shell.json`: connect is `openvpn3 session-start --config <name>`, disconnect `openvpn3 session-manage --config <name> --disconnect`. The `.ovpn` file isn't needed afterwards, so keep it somewhere private); keep awake and game mode are Ryoku's own (the same switch as Keep awake in Ryoku Controls). With an external screen connected, two display toggles appear: **mirror** shows the laptop screen on the external one too (click again to extend back, like Super+P), and **zoom** switches the external screen between 1x and 2x. Each external display's resolution and scale, set there or in Ryoku Settings > Displays, are remembered by its hardware identity (`~/.local/state/caelestia/displays.json`) and given back whenever it is plugged in again, which also recovers a monitor that comes up at a low fallback resolution. Mirroring is never remembered: a saved mirror breaks the lid handling (fixes/README.md, fix 14). Recording uses Ryoku's own recorder (fullscreen/region, with or without sound, pause/stop, recordings list from your Ryoku recordings folder).
- **Break reminders**: GNOME-style wellbeing breaks in Caelestia's look. **Eye breaks** (every 20 min of screen time, look away for 20 s) dim the screen with a countdown and close by themselves. **Movement breaks** (every 50 min, 10 min away) show a heads-up card a minute before, then cover every screen with "Time for a walk" and a countdown. For the first 20 s you can **Snooze** or **Skip** without a password, since you're plainly at the desk. After that the break is committed: shortcuts are held off (an empty Hyprland submap) and the opaque cover becomes an away sign for anyone passing ("Kamal is on a break · back in about 8 min, around 1:42 AM", the first name from your account). Any key or click, or the end of the break, locks the session through Ryoku's own lock, so the desktop is never left open while you walk. Being away (idle or locked) for a break's length counts as that break, and breaks wait while the mic or camera is in use or a fullscreen app is focused. Take one any time with `SUPER + SHIFT + B` or the walking-figure quick toggle in the utilities panel. Settings are in Nexus > Breaks (stored in `~/.config/caelestia/breaks.json`); `qs -c shell ipc call breaks status` shows the next break. If the shell crashes or reloads mid-break, it locks on restart (`$XDG_RUNTIME_DIR/caelestia-break.committed`).
- **Nexus settings**: trimmed of pages that do nothing on Ryoku (wallpaper & style, updates/plugins placeholders, weather location, colour engine, popup/toast settings). Its audio/bluetooth/network buttons open Ryoku's panels.
- **Adapters**: Caelestia's Colours follow Ryoku's live palette, Weather uses Ryoku's weather daemon, Players use MPRIS.
- **Hyprland**: Caelestia no longer injects Caps/Num Lock keybinds into Hyprland at runtime (it polls device state instead); Ryoku owns keybinds.

## Uninstall

```sh
python3 -I caelestia-bar.py uninstall
```

This restores your previous bar style and hands `BarProducts.qml` back to Ryoku. To remove the rest:

- delete the `caelestia-ryoku` block from `~/.config/hypr/user.lua`
- `ryoku reset quickshell/shell/modules/sidebar/Sidebar.qml` (the uninstall command does this)
- optionally `sudo rm -r /usr/lib/qt6/qml/Caelestia` and the AUR packages

## Troubleshooting

- **Bar fell back to Ryoku's default** after a Ryoku or Qt update: re-run `./install.sh` (add `--rebuild` to force a plugin rebuild).
- **`ryoku doctor` flags `BarProducts.qml`** after a Ryoku update: expected; re-run `./install.sh` to regenerate the fork from the new shipped file.

- **Shell keybinds do nothing after a Ryoku update** (Super+V clipboard, Super+K cheatsheet, launcher, Game Bar) and `qs log -c shell` repeats `Property 'styleOwns' of object Config is not a function`: a stale `user_edits` fork of `services/Config.qml` from an older install is shadowing Ryoku's. Re-run `./install.sh` (it resets that retired fork), or `ryoku reset quickshell/shell/services/Config.qml -y && ryoku-shell reload`. In general, `diff -r /usr/share/ryoku/config/quickshell ~/.config/ryoku/user_edits/quickshell` shows which forks lag the shipped files.
- **Controls show twice** (Ryoku's own panel plus Caelestia's): `patches/Sidebar.patch` no longer applies to this Ryoku version; Ryoku changed `Sidebar.qml`, so the patch needs re-porting.
- **Right/bottom edge of a window goes transparent**: capture `hyprctl clients -j | jq -c '.[]|select(.focusHistoryID==0)|[.class,.at,.size]'` and `hyprctl monitors -j | jq -c '.[0].reserved'` while it is happening. A tile of 80,30 1810x1020 with reserved `[60,10,10,10]` means the app did not redraw after a resize (the client's fault, not the frame).

## For maintainers: updating Caelestia

```sh
git clone https://github.com/caelestia-dots/shell.git caelestia-shell-src
python3 -I vendor-caelestia.py caelestia-shell-src
```

`vendor-caelestia.py` copies the Caelestia modules into `caelestia/cae/`, rewrites imports, and applies patches that each assert their target still matches, so an upstream change fails loudly. Then set `CAELESTIA_REV` in `install.sh` to the new commit.

## Layout

```
install.sh            one-shot installer
caelestia-bar.py      installs / uninstalls the bar style
vendor-caelestia.py   re-vendors Caelestia's QML (maintainers)
caelestia/            the bar style: Scene.qml, cae/ (vendored), cae-adapters/, cae-extras/
hypr/caelestia.lua    keybind block added to user.lua
patches/              Ryoku patches (Controls window hidden)
config/caelestia/     starter Caelestia settings
fixes/                this laptop's Ryoku fixes (clamshell, VNC, conda, Wispr Flow, SSH); manual, see fixes/README.md
```

## Credits and license

Caelestia shell by [soramanew and contributors](https://github.com/caelestia-dots/shell). Ryoku OS by its authors. This project is GPL-3.0, following upstream; see [LICENSE](LICENSE).
