# caelestia-ryoku

[Caelestia shell](https://github.com/caelestia-dots/shell) on **Ryoku OS 2.x**, with this machine's additions.

Ryoku 2.0's Ryostore ships an official, plain-QML port of Caelestia as a **subshell** (`caelestia`, by Ryoku). This repo does not vendor Caelestia any more. `build-subshell.py` takes that official item at a pinned Ryostore commit, adds the files in `layer/` and a short list of anchored patches (`layer/patches.py`), and builds it as its own store item, **`kcaelestia`** ("Caelestia (Kamal)"). `install.sh` serves it from this checkout as a personal Ryostore source and installs it the supported way: no C++ plugin to compile, no forks of Ryoku files.

Updating Caelestia therefore means updating the official item: bump `RYOSTORE_REV` in `build-subshell.py` and re-run `./install.sh`. New Caelestia releases reach Ryostore's default branch, `unstable-dev`, first; its `main` holds the stable versions and can be several behind. The pin is now on `unstable-dev` (item 2.8.0), because stable is still 2.5.0. Each patch asserts its anchor, so a change upstream fails the build instead of patching the wrong place.

## One Caelestia for both machines

The Intel laptop and the Apple Silicon Mac install the same item, from the same pin and the same `layer/`. It is QML with no compiled code, so nothing is built per processor.

- **Caelestia updates and additions** go in `RYOSTORE_REV` and `layer/`, and reach both machines.
- **Something one machine cannot do** is decided when it runs (hibernate, in `layer/patches.py`), not with a second version of a file.
- **A fix for one machine** goes in `fixes/`, or behind `MAC` in `install.sh`.

To update a machine, run *Update Ryoku*, then `git pull && ./install.sh`. The installer warns when Ryoku is older than `TESTED_RYOKU`, the oldest this Caelestia was tried on.

`.github/workflows/check.yml` builds the item on Intel and ARM on every push and fails if the two differ. Every Monday it opens an issue when Ryostore has a newer Caelestia than the pin. GitHub pauses that after 60 days without a commit; turn it back on in the Actions tab. A build cannot show the desktop, so look at it after an update.

## Install

On Ryoku OS 2.x, logged into the desktop:

```sh
git clone https://github.com/khamsakamal48/caelestia-ryoku.git
cd caelestia-ryoku
./install.sh
```

Re-run it after pulling this repo. It:

1. Installs the few packages the extras use (`libqalculate`, Material Symbols, Cascadia Code Nerd, `python-pillow`, `python-numpy`). `openvpn3` (AUR) is optional, for the VPN toggle.
2. Builds the item into `store/` (generated, not committed). Ryostore's own validation, behaviour lint, the item's tests, a QML compile check and `layer/tools/check_layer.py` (options the port removed) all run.
3. On first run, copies 1.x settings from `~/.config/caelestia` to `~/.config/ryoku/caelestia` (shell.json with its asset paths, `breaks.json`, `ai-usage.json`, the tray glyphs) and the break and display state from `~/.local/state/caelestia`. The old folders are left as a backup.
4. Adds `store/` as the Ryostore source **Kamal** (once), removes the official `caelestia` item (they share contribution ids), installs `kcaelestia` and applies its default preset. A re-run keeps the parts you picked in Ryoku Settings: app launcher, lock screen, quick settings and the rest.
5. Cleans up the 1.x install: the `Sidebar.qml` and `BarProducts.qml` forks, the old bar-style folders, and (after asking) the old C++ plugin in `/usr/lib/qt6/qml/Caelestia`. It lists the 1.x-only packages you can remove.
6. Writes the keybind block and the rule that floats Zen's picture-in-picture player (fix 28) in `~/.config/hypr/user.lua`.
7. Installs the wireless display helper (`cast/install.sh`, before the item), and asks before switching the Wi-Fi backend if it is still iwd.
8. Installs the KAMAL wordmark and the Fastfetch emblem (below).

Options: `--no-apply` installs without switching the shell, `--ssh` turns on the SSH server, `--lid-awake` keeps the machine running with the lid shut on power. It still sleeps after 30 minutes idle; turn on Keep awake to stop that.

### On an Apple Silicon Mac

Install Ryoku with [ryoku-mac](https://github.com/khamsakamal48/ryoku-mac) first, then run the same `./install.sh`; it detects the Mac. Differences:

- **Left out**: wireless display (card, shortcut and helper) and the boot splash, because the boot image belongs to Aurora. The KAMAL reload cover is still set.
- **Hibernate** in the session menu suspends instead.
- **Added**: tray icons, dark kitty, the fingerprint prompt in the corner of the lock screen, the voice typing card in the top right corner, a wallpaper that stays sharp while Wispr Flow runs, the wallpaper rotation watchdog, and the GNOME app and Ryoport window rules (see [fixes/README.md](fixes/README.md)).
- **First install** picks the Spotlight launcher and Ryoku's lock screen. Change either in Ryoku Settings; a re-run keeps your choice.

| Keys | Action |
|---|---|
| `SUPER + G` | Notification sidebar |
| `SUPER + I` | Nexus (Caelestia settings), floating |
| `SUPER + SHIFT + B` | Take a movement break now |
| `SUPER + SHIFT + K` | Utilities panel, searching for wireless displays (TVs) |
| `SUPER + Escape` | Ryoku Controls, as a drawer in Caelestia's frame |

The keybinds are routes on Ryoku's surface bus (`ryoku-shell ipc call shell openSurface '' 'caelestia#<name>'`); under another shell they do nothing.

## What is official and what is ours

From the official port (item 2.8.0, Caelestia v2.7.0 plus 7 later commits, upstream `d4880a2`, via Ryostore): the bar, frame and popouts, dashboard (media with lyrics, performance, weather, calendar), launcher with calculator, session menu, notification sidebar and Caelestia's own notification server, OSD on volume and brightness changes, utilities panel with recorder, Nexus, lock screen, desktop clock and visualiser, 46 colour palettes with smart scheme switching, wallpaper transitions, Ryoku's session actions. Caelestia's own region picker and annotation tool are not in the port; Ryoku's screenshot tool does that.

Added by `layer/`:

- **Controls drawer**: Ryoku's own Controls content, unchanged, drawn as a drawer on the right border of Caelestia's frame. It is the item's `sidebar` contribution, so Ryoku's own Super+Escape opens it; the contribution hands the request to the frame and closes Ryoku's host straight away.
- **AI usage**: a dashboard tab and a tile under the media card, with Claude plan limits and daily tokens from a dario proxy pool or this machine's `~/.cache/claude-usage.json`. Settings are in Nexus > Panels > Dashboard (`ai-usage.json`). Ryoku 2.x ships its `ryoku-ai-usage` collector without a timer, so the shell runs it itself: every 5 minutes by default, set by "Refresh interval" in the same settings.
- **Extra quick toggles** in the utilities panel, with hover tips: light/dark, night light, airplane mode, display mirror and zoom (only with an external display; each display's resolution and scale are remembered in `~/.local/state/ryoku/caelestia/displays.json`), and "take a break". The VPN toggle keeps polling after `openvpn3`'s browser login.
- **Keep awake** is one switch shown in two places, the utilities panel and Super+Escape. A sleep block started in a terminal (`ryoku-cmd-caffeine start`) turns it on in both when either panel opens, and the card says "Won't sleep while plugged in" when Ryoku's power settings have no sleep step.
- **Wireless display**: a card in the utilities panel that shows the screen on a Miracast TV, as Win+K does on Windows; see below.
- **Break reminders**: GNOME-style wellbeing breaks in Caelestia's look. **Eye breaks** (every 20 min of screen time, look away for 20 s) dim the screen with a countdown and close by themselves. **Movement breaks** (every 50 min, 10 min away) show a heads-up card a minute before, then cover every screen with "Time for a walk" and a countdown. For the first 20 s you can **Snooze** or **Skip** without a password, since you're plainly at the desk. After that the break is committed: shortcuts are held off (an empty Hyprland submap) and the opaque cover becomes an away sign for anyone passing ("Kamal is on a break · back in about 8 min, around 1:42 AM", the first name from your account). Any key or click, or the end of the break, locks the session through Ryoku's own lock, so the desktop is never left open while you walk. Being away (idle or locked) for a break's length counts as that break, and breaks wait while the mic or camera is in use or a fullscreen app is focused. Take one any time with `SUPER + SHIFT + B` or the walking-figure quick toggle in the utilities panel. Settings are in Nexus > Breaks (stored in `~/.config/ryoku/caelestia/breaks.json`); `ryoku-shell ipc call breaks status` shows the next break. If the shell crashes or reloads mid-break, it locks on restart (`$XDG_RUNTIME_DIR/caelestia-break.committed`).
- **Tray** reads Ryoku's tray daemon instead of Quickshell's SystemTray, so an app that quits doesn't leave a stale icon. `bar.tray.iconSubs` still works (see `fixes/README.md`, fix 8).
- **Small things**: your full name beside your photo in the dashboard (Nexus > Panels > Dashboard), a session-menu image picker (Nexus > Panels), real hibernate in the session menu (the port only suspends), the recordings list follows Ryoku's recorder folder, and the recorder card's title wraps.

Not carried over from 1.x, because the port now does it or Ryoku 2.0 changed it: the Notifs mirror and `NotifPopups.qml` (Caelestia runs its own notification server, so Do Not Disturb and history are Caelestia's), the launcher and Nexus trims (the port wires wallpaper and schemes to Ryoku), the lyrics fallback, the OSD-on-keys, Caps/Num Lock and adapter patches.

- **OpenVPN import**: Nexus > Network > Add provider > *Import .ovpn file* adds the file to `openvpn3` and as a VPN provider; the VPN switch then connects it, opening the browser if the server asks for a web login (up to 5 minutes to finish it). Needs `openvpn3`. Profiles that ask for a username and password outside the browser are not supported. Deleting the provider keeps the profile: `openvpn3 config-remove --config <name>`. Test: `python3 -I layer/tools/test_ovpn_import.py`.
- **Smooth Performance tab**: the network graph slides for the real sample period (1.5 s), and the memory reading keeps a fixed width so new values no longer resize the dashboard.

## Wireless display (Miracast)

Open Screen Share / Screen Mirroring on the TV, press `SUPER + SHIFT + K` (or Search on the card in the utilities panel), choose **Mirror** or **Extend**, and click the TV. Accept on the TV if it asks. Mirror sends the focused screen with sound; Extend adds a virtual 1080p screen to the right (`HEADLESS-TV`), which exists only while casting.

[FluxCast](https://github.com/IlyaP358/fluxcast) (`yay -S fluxcast`) does the casting. `cast/kamal-cast`, installed to `~/.local/bin`, searches with it and runs the cast as the user service `kamal-cast`, so a shell reload does not cut it.

- **Wi-Fi backend**: NetworkManager must use `wpa_supplicant`; iwd finds displays but cannot connect to them. Switch with `ryoku-wifi-backend wpa_supplicant` or in Ryoku Settings > Wi-Fi & internet.
- **Internet is very slow while casting** when the TV link and the Wi-Fi are on different channels, because one radio serves both (the card says so). At home, setting the router's 5 GHz channel to 149-161 should let them share one; this has not been tested here.
- **Limits**: 1080p at 30 fps, encoded on the CPU (about 1.3 cores); no copy-protected video; Chromecast-only and AirPlay-only TVs are not found.
- **It fails**: the TV sometimes ignores a request, so try again. FluxCast's log of the last cast is `$XDG_RUNTIME_DIR/kamal-cast/cast.log`; `fluxcast --doctor` checks the system.
- **Undo**: `cast/install.sh --uninstall`, `ryoku-wifi-backend iwd`, and remove the `fluxcast` package.

## KAMAL wordmark and Fastfetch emblem

**Wordmark.** `wordmark/install.sh` swaps Ryoku's `RYOKU` wordmark for `KAMAL`:

- **Shell reload**: imports `wordmark/kamal-reload.webp` with `ryoku-hub reload-cover import` and sets it as the reload cover.
- **Boot splash**: builds the Plymouth theme `ryoku-kamal` from Ryoku's with `wordmark/kamal-logo.png`, makes it the default and rebuilds the boot image. Ryoku's upgrade scriptlet (`ryoku-boot-apply`) resets the splash to `ryoku` on every update, so a pacman hook (`/etc/pacman.d/hooks/zz-kamal-plymouth.hook`, running `/usr/local/lib/kamal/plymouth-reassert`) rebuilds and re-selects `ryoku-kamal` afterwards.

Regenerate the images with `python3 -I wordmark/gen.py`; undo with `wordmark/install.sh --uninstall`.

**Fastfetch emblem.** `fastfetch/install.sh` sets the Fastfetch emblem to a **KAMAL circuit chip** (`fastfetch/chip.py`): a CPU die with KAMAL set in JetBrains Mono ExtraBold, pins on all four sides and traces fanning out to vias, all coloured from the theme's primary. It is animated continuously, in a seamless 4 s loop that kitty repeats forever: pulses of light keep running in along the traces (each pin flashes as one arrives), Matrix-style code rain (half-width katakana and digits) falls inside the die, kept faint behind the name, and once a loop the name decodes, each letter spinning through random glyphs K to L and locking in with a flash while the die outline flares. The board is pixel art scaled by a whole number, with the name and rain drawn over it at screen resolution, on a canvas exactly the size of the 32x16-cell emblem box (cell size measured from kitty's font, as kitty rounds it), so kitty draws it 1:1 with no blur. The frames share one 255-colour palette, which keeps the animation around 525 KB. It saves the still as `~/Pictures/ryoemblems/kamal.png` (shown as **KAMAL** in Ryoku Hub > Fastfetch > Emblem) and the animation next to the scripts. Fastfetch's own image logo shows one frame and Ryoku resets the logo type, so `renderer.sh` is hooked in with Ryoku's `// ryoku:renderer caelestia-ryoku/emblem` line in the Fastfetch config and runs Fastfetch with `--logo-type kitty-icat`, which lets kitty play the frames; with any other emblem picked in the Hub it draws as Ryoku would. While the hook is set the Hub locks the readout rows (emblem and colours stay editable); `ANIMATE=0` keeps it still. A user path unit, `kamal-emblem.path`, re-runs `refresh.sh` whenever Ryoku rewrites kitty's theme, so the colour follows the wallpaper. The old portrait of your account picture (`~/.face`, `fastfetch/portrait.py`) is still there: `STYLE=tint` (black and white tinted with the primary), `STYLE=pixel` (dithered grey pixels) or `STYLE=photo`, with `BACKGROUND=keep|dissolve|cut` and `BLOCKS=144` (0 for smooth); its background dimming uses the MODNet portrait-matting model (Apache-2.0, 25 MB, pinned and checksummed) run by onnxruntime from a private venv in `~/.cache/caelestia-ryoku`, which the chip style removes. The installer also keeps the readout clear of the emblem when a window is split: kitty re-wraps long lines onto the next row (under the emblem) when Hyprland shrinks a window after Fastfetch has printed, so CPU and GPU show just their names and PKGS a short count, keeping every line within a half-screen window (the longest ends at column ~84); Fastfetch's `disableLinewrap` cuts lines at the edge in anything narrower. Undo with `fastfetch/install.sh --uninstall`.

## Omarchy apps

`apps/install.sh` (not run by `install.sh`) installs Omarchy's own apps from its signed package repo, for x86_64 and Apple Silicon:

| App | For |
|-----|-----|
| Calculator (`omacalc`) | Calculator with a keypad |
| Monologue | Webcam recorder with trimming. Video only, no photos |
| Write (`omawrite`) | Notes in Markdown files |
| Gliff | Remote desktop for other Hyprland machines, over SSH |
| Signed | Sign and fill in PDFs |
| Omaview | Picture viewer and media player |
| Disktree | What is filling the disk |
| GNOME Calendar | Omarchy has no calendar app. Add a Google or Microsoft 365 account in Online Accounts |

The repo goes last in `/etc/pacman.conf`, so Aurora's and Ryoku's builds of Hyprland, Quickshell and the kernel still win. The user unit `omarchy-colors.path` passes the wallpaper palette to the apps, and open ones recolour at once. Undo with `apps/install.sh --uninstall`.

**Gliff** needs itself and an SSH server on the machine you connect to: run `apps/install.sh` and `fixes/ssh/setup-sshd.sh` there, then `gliff user@host` here. `gliff-probe all` checks a machine. A Mac has no supported hardware encoder, so it encodes on the CPU.

## Uninstall

```sh
ryostore remove subshells kcaelestia
ryostore sources remove kamal
```

Then pick another shell in Ryoku Settings, delete the `caelestia-ryoku` and `zen-pip` blocks from `~/.config/hypr/user.lua`, and optionally run `wordmark/install.sh --uninstall` and `fastfetch/install.sh --uninstall`. To go back to the official item: `ryostore install subshells caelestia`.

## Troubleshooting

- **Build fails with "anchor not found"**: the official item changed a file a patch edits. Update that entry in `layer/patches.py` and rebuild.
- **`qs log -c shell`**: look for paths under `store/unpacked/subshells/kcaelestia/`. After an update the old scene briefly coexists with the new one and logs "another handler is registered" for IPC targets; `ryoku-shell reload` clears it.
- **Right/bottom edge of a window goes transparent**: capture `hyprctl clients -j | jq -c '.[]|select(.focusHistoryID==0)|[.class,.at,.size]'` and `hyprctl monitors -j | jq -c '.[0].reserved'` while it happens. A tile that did not redraw after a resize is the client's fault, not the frame's.

## Layout

```
install.sh            installer (re-run to update)
build-subshell.py     official Caelestia item + layer/ -> store/ (a Ryostore source)
layer/qml/            files added to the item (qml/kamal/..., the Controls contribution)
layer/patches.py      anchored edits to official files
layer/behaviour-allowlist.json   reasons for the layer's timers and hyprctl calls (Ryostore lint)
hypr/caelestia.lua    keybind block added to user.lua
layer/tools/          build check, .ovpn import test, break chime
config/caelestia/     starter settings for a first install
cast/                 wireless display helper (Miracast, on FluxCast)
wordmark/  fastfetch/ KAMAL reload cover, boot splash (+ pacman hook), Fastfetch emblem
apps/                 Omarchy's apps in the wallpaper's colours (optional)
fixes/                this laptop's Ryoku fixes; manual except the font rule and the Zen player rule, see fixes/README.md
```

## Credits and license

Caelestia shell by [soramanew and contributors](https://github.com/caelestia-dots/shell). The plain-QML port by Ryoku. Ryoku OS by its authors. This project is GPL-3.0, following upstream; see [LICENSE](LICENSE).
