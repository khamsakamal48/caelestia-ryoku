# Machine fixes

Fixes for problems hit on this laptop under Ryoku (Arch, Hyprland 0.56,
October 2026). They are **not** installed by `install.sh`: after a fresh
Ryoku install, check each symptom first and apply only the fixes that are
still needed. A new Ryoku release (or the Fedora edition) may have fixed the
problem, or changed the files a fix hooks into.

| Fix | Symptom | Files |
|-----|---------|-------|
| [Conda guard](#1-conda-guard) | Clamshell daemon dead, lock screen loops, D-Bus tools fail in the session | `fish/conda-interactive-guard.fish` |
| [AC-awake clamshell](#2-ac-awake-clamshell) | Lid shut on AC with no monitor: laptop locks/suspends, VNC re-locks every ~2s | `clamshell/ryoku-clamshell`, `clamshell/ac-awake.conf` |
| [Panel off in clamshell](#3-panel-off-in-clamshell) | Lid shut with external monitor: panel stays on, external display lags/flickers | `clamshell/fix-clamshell.sh` |
| [wayvnc autostart](#4-wayvnc-autostart) | No VNC server after login | `hypr/user-blocks.lua` (wayvnc) |
| [Wispr Flow](#5-wispr-flow) | No tray icon; ghost frosted panel that eats clicks | `hypr/user-blocks.lua` (wispr-flow) |
| [Mac Command as Super over VNC](#6-mac-command-as-super-over-vnc) | From macOS Screen Sharing, ⌘ does nothing as Super | `xkb/rules/macvnc`, `xkb/symbols/macvnc_pc`, `hypr/user-blocks.lua` (wayvnc) |
| [Wallpaper socket crash](#7-wallpaper-socket-crash) | "Quickshell has crashed" dialog at login or after `ryoku update` | `quickshell/wallpaper-socket-crash.patch` |
| [Tray icons](#8-tray-icons) | Blurry full-colour app icons (Slack, Teams, Rusty Teams, Wispr Flow, ZapFast) in the bar tray | `tray-icons/apply.sh`, `tray-icons/icons/` |
| [rclone sleep](#9-rclone-sleep) | Lid shut, then on open: black screen with only a cursor, or a frozen lock screen | `sleep/rclone-sleep@.service`, `sleep/rclone-{gdrive,onedrive}.service`, `sleep/dario-backup-sleep.conf` |
| [Ryo app windows](#10-ryo-app-windows) | Ryoku Settings opens over the bar; Ryoport's SSH terminal and other Ryo apps open as small floating windows outside the gaps | `hypr/user-blocks.lua` (ryo-apps-tile) |
| [Clipboard in RDP/VM](#11-clipboard-in-rdpvm) | Ctrl+C in a Windows RDP/VM window needs 2-3 tries; Ctrl+X loses the text | `clipboard/wl-clip-persist` |
| [Wallpaper auto-rotate](#12-wallpaper-auto-rotate) | Auto-rotate in the wallpaper picker is clicked, but the wallpaper never changes | `wallpaper/restart-rotation.sh`, `wallpaper/rotation-watchdog.{sh,service,timer}` |
| [Theme stuck on dark](#13-theme-stuck-on-dark) | Shell stays dark in daytime; light mode and the sunrise/sunset Variant do nothing | none (settings only) |
| [Mirror breaks clamshell](#14-mirror-breaks-clamshell) | Lid shut with HDMI and power: external monitor is black with flickering text at the bottom | none (`ryoku-monitor` only) |
| [OpenSSH server](#15-openssh-server) | No SSH access to the laptop; the one-line setup fails in fish | `ssh/setup-sshd.sh` |
| [Docked laptop suspends](#16-docked-laptop-suspends) | Lid shut with HDMI and power: works, then goes unreachable about 30 minutes later; black screen on opening the lid | none (`ryoku-power` only) |
| [Black lock after display sleep](#17-black-lock-after-display-sleep) | Lid shut with HDMI: after the monitor sleeps or switches input while locked, HDMI and VNC are black and ignore clicks | `lock/lock-surface-watchdog.{sh,service}` |
| [Docked suspend on monitor sleep](#18-docked-suspend-on-monitor-sleep) | Lid shut with HDMI and power: unreachable over SSH/VNC after the screens turn off; on opening the lid the panel is black with only a cursor | `clamshell/install.sh`, `lock/lock-surface-watchdog.sh` |
| [Kitty stays dark](#20-kitty-stays-dark) | Kitty turns light when Ryoku is in light mode | `kitty/install.sh`, `kitty/kitty-dark.{sh,path,service}` |
| [Files in OpenXplorer](#21-files-in-openxplorer) | RyoVM's server FILES button opens Nautilus (Home) instead of the default file manager; sftp links and Caelestia's recording folder button ignore it too; OpenXplorer "doesn't open" because it reuses a window on another workspace, or can't mount a password sftp server | `openxplorer/openxplorer-window`, `quickshell/ryovm-files-apply.sh`, `quickshell/ryovm-files-default-fm.patch` |
| [Lid shut in a bag stays awake](#22-lid-shut-in-a-bag-stays-awake) | Lid shut on battery (Keep Awake or not), laptop goes in the bag and runs hot for hours | `clamshell/ryoku-lid-guard`, `clamshell/ryoku-lid-guard@.service`, `sleep/dario-backup-sleep.conf` |

Apply them in this order: fix 1 was the root cause behind most of the rest.

## 1. Conda guard

**Root cause.** SDDM starts the desktop through `fish -l`. `conda init` adds
an unguarded hook to `~/.config/fish/config.fish`, so conda's `bin/` landed
ahead of `/usr/bin` for Hyprland and every session service. Conda ships its
own `dbus-monitor`, which cannot find the system bus, so `ryoku-clamshell`
timed out waiting for login1 and never started.

**Check.** Only needed if conda (miniconda/anaconda) is installed. From a
terminal inside the session:

```sh
systemctl --user show-environment | grep -i conda   # any output = affected
systemctl --user status ryoku-clamshell             # failed = affected
```

**Apply.** Wrap the `# >>> conda initialize >>>` block in
`~/.config/fish/config.fish` in `if status is-interactive` ... `end`, as in
`fish/conda-interactive-guard.fish`. Re-running `conda init` rewrites the
inner block but keeps the guard. Log out and back in.

## 2. AC-awake clamshell

**Problem.** Stock `ryoku-clamshell` keeps the laptop awake with the lid shut
only on AC **and** with an external display. Otherwise every close path (the
lid bind, `lid sync` on each config reload, the daemon) runs lock-and-suspend,
so headless use over VNC re-locked every ~2s after unlocking. The wrapper
changes the policy to "on AC" alone, and only turns off the laptop panel when
an external display exists to take over. With no output left, wayvnc exits and
reopening the lid brings the panel back at the wrong scale. On battery it still
locks and suspends.

**Check.** The wrapper sources `/usr/bin/ryoku-clamshell` and overrides
`clamshell_wanted` and `disable_internal_panels`, and repeats its command
dispatch. Before applying on a new release, confirm those still exist:

```sh
grep -nE '^(clamshell_wanted|disable_internal_panels|on_ac|external_connected|run_daemon|cmd_lid)\(\)' /usr/bin/ryoku-clamshell
sed -n '/^  case "\$cmd" in/,/^  esac/p' /usr/bin/ryoku-clamshell   # compare with the wrapper's case block
```

If they are renamed or the dispatch differs, port the two overrides by hand.
`install.sh` refuses to run if the overridden functions are gone.

**Apply.** See fix 18: the first install (wrapper in `~/.local/bin`) was
deleted by `ryoku doctor` during the 2026-11-07 update, so the wrapper now
lives in `~/.local/lib/ryoku-fixes/bin` and `install.sh` wires it up:

```sh
bash fixes/clamshell/install.sh
```

**Undo.** `bash fixes/clamshell/install.sh --uninstall`.

## 3. Panel off in clamshell

**Problem.** `ryoku-clamshell` disables the panel with a runtime
`hyprctl eval hl.monitor({ disabled = true })`. Hyprland 0.56 acknowledges it
without applying it, so the panel stayed live behind the shut lid. A monitor
rule evaluated at config load does apply, so the block checks the lid and
display state at load time and reloads the config on every lid edge.

**Check.** Close the lid with an external monitor connected, then run
`hyprctl monitors`. If `eDP-1` is still listed, the bug is still there.

**Apply.** `bash fixes/clamshell/fix-clamshell.sh` writes the
`clamshell-panel-off` block into `~/.config/hypr/user.lua`, using the panel's
detected connector name, and reloads Hyprland. It backs up `user.lua` first
and is safe to re-run. Undo with `--uninstall`.

## 4. wayvnc autostart

**Problem.** Ryoku's Hyprland uses a Lua config and never reads
`hyprland.conf`, so `exec-once = wayvnc` never ran. wayvnc also exits when its
output goes away and nothing restarted it.

**Check.** `pgrep -a wayvnc` after login.

**Apply.** Paste the `wayvnc` block into `~/.config/hypr/user.lua`. It needs
`wayvnc` installed and `~/.config/wayvnc/config`. That file is not in this
repo because it holds the password. This machine used `address=0.0.0.0`,
`port=5901`, `enable_auth=true` with `username=` and `password=`, and
`rsa_private_key_file=~/.config/wayvnc/rsa_key.pem`. Generate a fresh key
with `ssh-keygen -m pem -f ~/.config/wayvnc/rsa_key.pem -t rsa -N ""`.
Logs: `journalctl --user -t wayvnc`.

## 5. Wispr Flow

**Problems.**
- Electron checks for `org.kde.StatusNotifierWatcher` once at startup. If the
  tray daemon is not up yet, the app runs with no tray icon all session.
- Hyprland has no XDG autostart, so `~/.config/autostart/wispr-flow.desktop`
  never ran.
- The transparent "Status" overlay got blur, rounding and shadow, and swallowed
  clicks under Wayland.

**Apply.** Install Wispr Flow and turn on "Open at login" in the app, then
paste the `wispr-flow` block into `~/.config/hypr/user.lua`.

## 6. Mac Command as Super over VNC

**Problem.** macOS Screen Sharing sends the Command key as `Alt_L` and never
sends Option at all. wayvnc passes that on as Alt, so no Super binding fires
from the Mac. The fix gives wayvnc its own XKB rules: a copy of `symbols/pc`
in which `Alt_L` exists only on `<LWIN>`, and `<LWIN>` carries only `Mod4`.
wayvnc looks keysyms up in its own keymap, so the Mac's "Alt" now presses
Super. The laptop's own keyboard is untouched. Trade-off: there is no Alt
key over VNC from Screen Sharing.

**Check.** Connect from Screen Sharing, run `kitty +kitten show_key -m kitty`
and press ⌘. `LEFT_ALT` means the fix is needed; `LEFT_SUPER` means it is
applied or no longer needed.

**Apply.**

```sh
install -Dm644 fixes/xkb/rules/macvnc ~/.config/xkb/rules/macvnc
install -Dm644 fixes/xkb/symbols/macvnc_pc ~/.config/xkb/symbols/macvnc_pc
xkbcli compile-keymap --rules macvnc --layout us | grep -E 'key <(LALT|LWIN)>'
```

The last line should show `<LALT>` as `Meta_L` and `<LWIN>` as
`Super_L, Alt_L`. Then use the `wayvnc` block from `hypr/user-blocks.lua`
(it sets `XKB_DEFAULT_RULES=macvnc`) and restart wayvnc by logging out and
back in. `macvnc_pc` is a copy of `/usr/share/X11/xkb/symbols/pc` with five
lines changed; on a new xkeyboard-config, diff it against the system file
before installing.

**Undo.** Delete both xkb files and drop `XKB_DEFAULT_RULES=macvnc` from the
wayvnc block.

## 7. Wallpaper socket crash

**Problem.** Ryoku's `modules/wallpaper/Wallpaper.qml` sets
`connected = false` inside the ryogami `Socket`'s `onError` handler. When
ryogami restarts (login, or an update restarting session daemons), the
socket gets `PeerClosedError`. Setting `connected = false` there frees the
`QLocalSocket` while Quickshell 0.3.2's `Socket::onSocketError` is still
running. It then calls `deleteLater()` on null and the shell segfaults.
The log shows `QObject::disconnect: Unexpected nullptr parameter` right
before the crash. The patch defers the disconnect with `Qt.callLater`.

**Check.**

```sh
grep -n -A2 'onError' /usr/share/ryoku/config/quickshell/shell/modules/wallpaper/Wallpaper.qml
```

`connected = false` directly under `onError: {` means the bug is still
there. Also check the Quickshell version: a release newer than 0.3.2 may
null-check the socket in `onSocketError`.

**Apply.** Fork the file into the overlay so updates keep it, then patch
both the fork and the live copy. Quickshell reloads the shell by itself.

```sh
d=~/.config/ryoku/user_edits/quickshell/shell/modules/wallpaper
install -Dm644 /usr/share/ryoku/config/quickshell/shell/modules/wallpaper/Wallpaper.qml $d/Wallpaper.qml
patch -d ~/.config/ryoku/user_edits/quickshell/shell -p1 < fixes/quickshell/wallpaper-socket-crash.patch
cp $d/Wallpaper.qml ~/.config/quickshell/shell/modules/wallpaper/Wallpaper.qml
systemctl --user restart ryogami   # the shell must stay up
```

**Undo.** `ryoku reset ~/.config/quickshell/shell/modules/wallpaper/Wallpaper.qml`.

## 8. Tray icons

**Problem.** Electron apps (Slack, Teams for Linux, Wispr Flow) send their tray icon as a tiny
full-colour pixmap. Caelestia scales it up and, with "recolour" on, tints it
by its dominant colour, so it shows as a blurry blob next to the crisp
theme glyphs.

**Fix.** `tray-icons/icons/` holds one single-colour glyph per app, named
after the tray item's Id. `apply.sh` copies them to
`~/.config/caelestia/assets/tray-icons/` and adds a `bar.tray.iconSubs`
entry per Id to `~/.config/caelestia/shell.json`. Caelestia tints the glyph
with the theme, and app updates do not touch either file. It asks before
changing anything (`-y` skips the question) and is safe to re-run.

**Apply.** After `./install.sh`, with the apps installed:

```sh
fixes/tray-icons/apply.sh
```

**Add an app.** Find its Id while it runs, then drop a white-on-transparent
glyph (SVG, or a square PNG, 44px or 88px, with a small margin round the mark) named
`<Id>.svg` or `<Id>.png` into `tray-icons/icons/` and re-run `apply.sh`.

```sh
busctl --user get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher \
    org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems
busctl --user get-property <bus name> /StatusNotifierItem org.kde.StatusNotifierItem Id
```

The Slack and Teams glyphs are the apps' own marks with every shape filled
white. Rusty Teams (tray Id `rusty-teams`) reuses the Teams glyph. ZapFast (a WhatsApp client, tray Id `zapfast`) gets the WhatsApp mark,
rendered from the Font Awesome glyph (U+F232) in JetBrainsMono Nerd Font. An override replaces the app's icon in every state, so unread badges
no longer show in the tray.

**Undo.** Remove the entries from `bar.tray.iconSubs` in `shell.json`.

## 9. rclone sleep

**Problem.** `rclone-gdrive` and `rclone-onedrive` are user services serving
FUSE mounts. On suspend, systemd freezes `user.slice` (rclone included) after
NetworkManager has dropped the network. Any process touching `~/GDrive` or
`~/OneDrive` then waits in D state on a server that cannot answer. The freeze
times out (`Failed to freeze unit 'user.slice': Connection timed out`), the
kernel freeze fails (`tasks refusing to freeze` in `fuse_dentry_revalidate`),
and `systemd-sleep` gives up with `Device or resource busy`. logind retries
about every 100s while the lid is shut, and each attempt leaves the session
frozen for most of that time. Opening the lid lands in one of those windows.

**Check.**

```sh
journalctl -b -1 | grep -E "Failed to freeze unit|refusing to freeze|fuse_"
```

**Apply.** The unit stops both mounts before `sleep.target` and starts them
again on resume. The mount services restart on failure until the network is
back.

```sh
sudo install -Dm644 fixes/sleep/rclone-sleep@.service /etc/systemd/system/rclone-sleep@.service
sudo systemctl daemon-reload && sudo systemctl enable rclone-sleep@$USER.service
```

Test with `systemctl suspend`. After resume, `journalctl -b -u rclone-sleep@$USER`
should show the stop and start, and `mount -t fuse.rclone` both mounts.

The hourly root `dario-backup` job writes to `~/OneDrive`, so it can be the
stuck client. Its drop-in stops it before `sleep.target`; the stop timeout's
SIGKILL clears a FUSE wait:

```sh
sudo install -Dm644 fixes/sleep/dario-backup-sleep.conf /etc/systemd/system/dario-backup.service.d/sleep.conf
sudo systemctl daemon-reload
```

The mount units themselves must unmount lazily. With a plain
`fusermount -u`, a stop while any program has a file open under the mount
fails with `Device or resource busy`. rclone still exits, leaving a dead FUSE
mount behind (`Transport endpoint is not connected`), and every later start fails
`AssertPathIsDirectory`. On 2026-12-16 a sleep stop at 02:10 left `~/OneDrive`
like that until it was cleared by hand. `sleep/rclone-{gdrive,onedrive}.service`
use `fusermount3 -uz` instead:

```sh
install -m644 fixes/sleep/rclone-gdrive.service fixes/sleep/rclone-onedrive.service ~/.config/systemd/user/
systemctl --user daemon-reload
```

To recover a mount that is already dead: `fusermount3 -uz ~/OneDrive`, then
`systemctl --user reset-failed rclone-onedrive && systemctl --user start rclone-onedrive`.

On 2026-12-15 this fix was found **not installed** (`rclone-sleep@kamal.service`
not-found), and suspends on 12-14 and 12-15 failed exactly this way; see fix 22.

**Undo.** `sudo systemctl disable rclone-sleep@$USER.service` and delete the unit;
delete `/etc/systemd/system/dario-backup.service.d/sleep.conf`.

## 10. Ryo app windows

**Problem.** Ryoku's shipped `~/.config/hypr/modules/window_rules.lua` floats
its own apps at fixed sizes: Ryoku Settings (`Super+,`) at 99% x 96% of the
monitor, which covers the Caelestia bar and border, and Ryoport's SSH terminal
(`kitty --class ryoport-ssh`), Ryostore, ryovm and Welcome at small centred
sizes. Floating windows skip the tiling layout, so they get neither the gaps
nor the space the bar reserves.

**Fix.** The block in `user.lua` (loaded last, never touched by updates) tiles
the terminal-class windows (`dev.ryoku.ryoport_ssh`, `ryostore`, `ryoku-rashin-setup`).
The Quickshell apps cannot tile: each sets a `minimumSize` of 980-1180px, and
Hyprland keeps them floating even when asked to tile. They stay floating,
sized to the area a tiled window gets (`monitor_w - 110` x `monitor_h - 60`)
and centred inside the reserved area. Ryoku Settings caps its own height at
`(monitor_h - 56) * 0.99`, so it ends up 6px shorter than a tile.

**Check.** Open Ryoku Settings and a Ryoport SSH session, then compare them
with a normal tiled window in `hyprctl clients`. On this laptop (1920x1080,
gaps 18, border 2, bar reserving 60/10/10/10) a tile is 1810x1020 at (80,30).

**Apply.** Copy the `ryo-apps-tile` block from `hypr/user-blocks.lua` into
`~/.config/hypr/user.lua` and run `hyprctl reload`. Rules apply when a window
opens, so close and reopen the app (for the hub, make sure the `qs -c hub`
process has exited). If the bar width, `gaps_out` or `border_size` changes,
recompute the 110/60 margins. If an app floats at the wrong size after a Ryoku
update, Ryoku renamed its class or title: check `hyprctl clients` and update
the match.

**Ryoport workspaces.** The `ryoport-workspaces` block in `hypr/user-blocks.lua`
tiles Ryoport's SPICE/VNC/RDP windows and SSH terminals (Ryoku now names the SSH
class `dev.ryoku.ryoport_ssh`). A machine display opens on a fresh workspace and
switches to it; an SSH terminal joins the workspace of an open machine window,
else takes a fresh one. Copy it into `~/.config/hypr/user.lua` and `hyprctl reload`.

## 11. Clipboard in RDP/VM

**Problem.** The Ryoku shell daemon runs `wl-clip-persist --clipboard regular`,
which re-owns the Wayland clipboard whenever its owner changes, so a copy
survives the source app closing. FreeRDP (and SPICE) announce a copy to Wayland
without sending the data until something pastes. `wl-clip-persist` fetches it
at once and takes the selection over, which races with the guest's next
update: the first Ctrl+C is lost, a retry sometimes wins, and Ctrl+X deletes
the text before the copy has landed. Seen with `xfreerdp3 +clipboard`
(winpodx container) and virt-manager.

**Check.** Copy in a Windows RDP/VM app. If one Ctrl+C often fails to paste,
and `pgrep -a wl-clip-persist` shows a process, test by freezing it:
`kill -STOP $(pgrep wl-clip-persist)`. If copy then works, the fix applies.

**Apply.** The daemon starts the program by name and restarts it when it
dies, so killing it does not stick. `~/.local/bin` is first in its `PATH`, so a
stand-in that only sleeps works:

```sh
install -Dm755 fixes/clipboard/wl-clip-persist ~/.local/bin/wl-clip-persist
pkill -x wl-clip-persist   # the daemon restarts it, now as the stand-in
```

**Trade-off.** A copy no longer outlives the app it came from: copy, then
close the source app, and the paste is empty. Ryoku's clipboard history
(Super+V) is separate and still keeps entries.

**Undo.** `rm ~/.local/bin/wl-clip-persist`, then `systemctl --user restart ryoku-shell`.

## 12. Wallpaper auto-rotate

**Problem.** The auto-rotate button in the wallpaper picker's filter bar
(Super+W, or Ctrl+R inside the picker) looks like it does nothing. It is not
broken. The button asks the ryogami daemon (`wall.random_start`) to apply a
random wallpaper every `general.randomInterval` seconds, and the default is
300. So the first change comes 5 minutes after the click, not right away. A
second click stops it again (the button stays highlighted while it runs).
The button only starts rotation for the running daemon. The
"Rotate automatically" setting (`general.randomRotate`) is the saved switch.
This is not the iNiR "Shuffle wallpapers" option (`background.autoWallpaper`
in `shell.json`): the Ryoku shell (`qs -c shell`) does not use that option.

**Check.** Ask the daemon whether rotation is running:

```sh
python3 -I -c 'import socket,json; s=socket.socket(socket.AF_UNIX); s.connect("/run/user/1000/ryogami.sock"); s.sendall(json.dumps({"id":1,"method":"wall.rotation_status","params":{}}).encode()+b"\n"); print(s.recv(4096).decode())'
```

`"active":false` means rotation is off. While it runs, every wallpaper change
also rewrites `~/.cache/ryoku/colors.json`, so `ls -l --time-style=+%T`
on that file shows the time of the last change. With the test settings below,
changes came 30 s apart (tested 2026-10-30).

**Apply.** `~/.config/ryoku/ryogami.json` is a Ryoku store (`ryoku owner`),
so change it in the GUI, not by hand. Open the wallpaper picker's settings and
go to **Automation**. Under **Random rotation**:

- turn on **Rotate automatically**
- set **Interval** in seconds (minimum 10)
- keep at least one of **Include images / video / Wallpaper Engine** on. If all
  three are off, the button shows "Select at least one random source category"
  and does not start

To test, set Interval to 30 and watch for a change, then set it back.

**Stuck rotation.** Rotation can report `"active":true` and still never
change the wallpaper. On 2026-10-30 it stayed active for over 13 minutes on
the 300 s default with no change to `colors.json`, while both displays were
on and the screen was unlocked. The ryogami log showed no error. Stopping
and starting it again fixed it: the first change came exactly 300 s after
the restart. Clicking the button earlier had not fixed it, but this did:

```sh
fixes/wallpaper/restart-rotation.sh       # interval from settings (300 s default)
fixes/wallpaper/restart-rotation.sh 30    # test: a change every 30 s
```

It sends `wall.rotation_stop`, then `wall.random_start` with the same
interval and sources the button reads from **Automation**, then checks
that ryogami reports rotation active. Like the button, it lasts until logout
or a ryogami restart. Run it again after login if rotation sticks again.

What leaves it stuck is unknown. The manual-pause state below may be the
cause.

**Watchdog (keeps it rotating).** The restart does not last. From 2026-10-31
to 11-02 the laptop stayed awake in clamshell for 36 h on a 3590 s interval
with rotation active, and the wallpaper never changed. ryogami's timer also
pauses during suspend and starts over whenever the daemon restarts (twice at
every login), so a long interval may never be reached. The watchdog checks
once a minute. When **Rotate automatically** is on, rotation is active, and
`~/.cache/ryogami/outputs.json` has not changed for the interval plus 60 s of
wall-clock time, it gets ryogami to swap right away. It does this by running
rotation at 10 s until the wallpaper changes, then restarting it at the
interval from settings. ryogami still picks the wallpaper, so the sources,
favourites and weather match settings still apply. Picking a wallpaper by
hand resets the countdown. Stopping rotation with the picker button keeps the
watchdog away.

```sh
install -Dm755 fixes/wallpaper/rotation-watchdog.sh ~/.local/bin/ryogami-rotation-watchdog
install -Dm644 -t ~/.config/systemd/user fixes/wallpaper/rotation-watchdog.{service,timer}
systemctl --user daemon-reload && systemctl --user enable --now rotation-watchdog.timer
```

Check with `journalctl --user -u rotation-watchdog`: a forced swap logs
"forcing a swap" and then "wallpaper swapped". Tested 2026-11-02: with the
state file aged past 3590 s, the wallpaper changed 12 s later and rotation
was back on 3590 s. After a long suspend, expect a swap within a minute of
waking. Undo: `systemctl --user disable --now rotation-watchdog.timer`, then
delete the two units, the script and
`~/.local/state/ryoku/rotation-watchdog.json`.

**Not verified.** Whether rotation started with the button survives a logout
or a `systemctl --user restart ryogami`, and whether picking a wallpaper by
hand pauses rotation. The daemon has a manual-pause state, so that pause is
likely. If rotation stops on its own, use the **Rotate automatically** setting,
not the button.

**Undo.** Turn off **Rotate automatically**, or click the button again.

## 13. Theme stuck on dark

**Problem.** The wallpaper picker's **Theme** tab offers **Smart** as the
**Colour character** (`schemeType: scheme-smart` in
`~/.config/ryoku/matugen.json`). matugen 4.2.0 supports it, but the Ryoku
shell's own paint worker only knows the other nine scheme types. Every
repaint then fails, so `~/.cache/ryoku/colors.json` stops changing and the
shell keeps its last palette. Light mode, the moon button in the picker and
**Variant: Sun (follows sunrise/sunset)** all save correctly but have no
effect. Seen 2026-10-30: dark at 11:30 am, last palette written at 00:42 the
night before.

**Check.**

```sh
journalctl --user -u ryoku-shell --since today | grep 'unknown schemeType'
jq -c '{mode,schemeType}' ~/.config/ryoku/matugen.json
```

`paintWorker matugen: unknown schemeType "scheme-smart"` means this fix
applies. A newer Ryoku release may add Smart to the shell: check
`grep -q scheme-smart $(command -v ryoku-shell) && echo supported || echo unsupported`.

**Apply.** `matugen.json` is a Ryoku store (`ryoku owner`), so use the GUI.
In the wallpaper picker (Super+W), click the gear icon and open **Theme**:

- set **Colour character** to anything but **Smart** (Vibrant was used here;
  Tonal spot is matugen's default)
- set **Variant** to **Sun (follows sunrise/sunset)**, or to **Light** or
  **Dark**

The palette repaints within a second or two. After the change here,
`colors.json` was rewritten with a light background (`#fbfbe4`) and the
error stopped.

**Not verified.** Whether **Variant: Smart** (`mode: smart`) has the same
problem, and whether **Sun** switches at the right times for the saved
location (`general.locale`).

**Undo.** Pick another Colour character or Variant in the same tab.

## 14. Mirror breaks clamshell

**Problem.** With HDMI and power connected and the lid shut, the external
monitor (BenQ GW2490) showed only a black screen with flickering text at the
bottom. The saved display layout had HDMI-A-1 set to **mirror** the laptop
panel (`mirror = "eDP-1"` in `~/.config/hypr/monitors.lua` and
`~/.config/ryoku/monitors-applied.json`). Super+P (`ryoku-monitor toggle`)
saves mirroring, and every hotplug calls the saved layout back. Closing the lid
turns eDP-1 off, so the monitor mirrors a display that is off. Hyprland then
turns eDP-1 back on so the mirror has a source, the lid handling (fix 3 and
`ryoku-clamshell`) turns it off again, and they keep fighting. On 2026-10-31
the Hyprland log showed `eDP-1 enabledState changed` 2,568 times in one
session, and `ryoku-shell` crashed with "The Wayland connection experienced a
fatal error". Mirroring and clamshell cannot work together.

**Check.**

```sh
grep -n 'mirror' ~/.config/hypr/monitors.lua
jq -c '.monitors[] | {output, mirror}' ~/.config/ryoku/monitors-applied.json
grep -c 'eDP-1 enabledState changed' "$(ls -t $XDG_RUNTIME_DIR/hypr/*/hyprland.log | head -1)"
```

A `mirror = "eDP-1"` on the external output means this fix applies. A count
in the hundreds or thousands confirms the panel is switching on and off.

**Apply.** Both files belong to `ryoku-monitor`, so change them through it
(or Ryoku Hub > Displays, Super+comma). Back up first, then extend:

```sh
mkdir -p ~/.config/ryoku/backup-mirror && cp ~/.config/ryoku/monitors-applied.json ~/.config/hypr/monitors.lua ~/.config/ryoku/backup-mirror/
ryoku-monitor extend
```

`extend` clears the mirror, but it also re-runs the DPI pass and deletes the
saved layout. Here it moved the laptop panel from scale 1 to 1.5. To put the
panel back at 1x and save a layout with no mirror:

```sh
ryoku-monitor apply '[{"output":"eDP-1","mode":"1920x1080@60.00","position":"0x0","scale":1,"transform":0,"vrr":0,"mirror":"","cm":"srgb","sdrbrightness":1,"disabled":false}]'
hyprctl monitors -j | jq '.[] | {name, scale, mirrorOf}'
```

`mirrorOf` should be `"none"`. The next time the monitor is plugged in, it
comes up as a separate display to the right of the panel. Don't press Super+P
while docked: it turns mirroring back on.

**Not verified.** Applied on 2026-10-31 with the monitor unplugged, so a lid
close with HDMI connected is still untested. The fix 3 block in `user.lua`
was written for Hyprland 0.56, and this laptop is now on 0.57. If the panel
still flickers when docked without mirroring, test without that block
(`fix-clamshell.sh --uninstall`).

**Undo.** Copy the two backed-up files back, then `hyprctl reload`, or press
Super+P with the monitor connected.

## 15. OpenSSH server

**Problem.** `openssh` is installed but `sshd` is disabled, so the laptop
can't be reached over SSH. The one-line bash setup
(`sudo install ... <<< $'PermitRootLogin no\n...'`) fails in fish with
"Expected a string, but found a redirection", because fish has neither `<<<`
nor `$'...'`.

**Check.** `systemctl is-active sshd` prints `inactive`.

**Apply.** The script is bash, so it runs the same from fish. It asks for the
sudo password:

```sh
fixes/ssh/setup-sshd.sh
```

It installs `openssh` if it is missing and writes
`/etc/ssh/sshd_config.d/10-local.conf` (`PermitRootLogin no`,
`MaxAuthTries 4`). It checks the config with `sshd -t`, enables and starts
`sshd`, then prints the LAN address to connect to (Docker bridges are left
out). The fish one-liner it replaces, which also works:

```fish
printf 'PermitRootLogin no\nMaxAuthTries 4\n' | sudo install -Dm644 /dev/stdin /etc/ssh/sshd_config.d/10-local.conf; and sudo systemctl enable --now sshd
```

Password login stays on because `~/.ssh/authorized_keys` was empty. Once a
key is copied in (`ssh-copy-id kamal@<laptop-ip>` from the other machine), add
`PasswordAuthentication no` to the drop-in and `sudo systemctl reload sshd`.
No firewall runs on this laptop, so port 22 is open to the LAN. Tested
2026-10-31: `sshd` active.

**Undo.** `fixes/ssh/setup-sshd.sh --uninstall`.

## 16. Docked laptop suspends

**Problem.** With HDMI and power connected, closing the lid worked: the panel
went off and the laptop stayed awake (fix 14 held). About 30 minutes later the
laptop stopped answering on the network, and opening the lid gave a black
screen. That suspend did not come from the lid. Ryoku's idle policy suspends
after 1800 s idle on AC (`ac.suspendSec`), and with the lid shut nothing
counts as input. On 2026-11-08 the lid closed at 11:23:58 and the idle steps
fired at the expected times: dim 11:28:56, lock 11:33:56, screens off
11:34:56, `ryoku-shell suspend` 11:53:56 (`PM: suspend entry (s2idle)`).
Opening the lid at 12:02:45 woke the laptop to a black screen. The cause of
the black screen is not known, because the Hyprland log lived in
`$XDG_RUNTIME_DIR` and was lost when the laptop rebooted.

**Check.** `ryoku-power idle get ac.suspendSec` prints `1800`, and the journal
shows the idle suspend:

```sh
journalctl -b -1 | grep -E 'on-ac && ryoku-shell suspend|PM: suspend entry'
```

**Apply.** Turn off idle suspend on AC (a timeout of 0 skips that stage, see
`/usr/bin/ryoku-idle`). Battery suspend after 15 minutes stays on. The second
command renders `hypridle.conf`, because `set` alone does not:

```sh
ryoku-power idle set ac.suspendSec 0
ryoku-idle apply
grep -c 'on-ac && ryoku-shell suspend' ~/.config/ryoku/hypridle.conf   # 0
```

The same setting is on Ryoku Hub > Machine. On AC the laptop still locks and
turns its screens off when idle, but it no longer sleeps. It also stays awake
on AC with the lid open and no monitor connected. Applied 2026-11-08. A lid
close of more than 30 minutes while docked has not been tested since.

**Undo.** `ryoku-power idle set ac.suspendSec 1800 && ryoku-idle apply`.

## 17. Black lock after display sleep

**Problem.** With the lid shut and HDMI as the only display, the idle timer
locked the session (20:29 on 2026-11-08). Later the MacBook sharing the
monitor slept, and the monitor switched inputs, so at 20:53:25 HDMI-A-1 went
away. That left Hyprland with no output at all (eDP-1 is disabled in
clamshell). wayvnc exited ("No fallback outputs left") and was restarted.
The Quickshell lock client logged `There are no outputs - creating placeholder
screen` and never created a lock surface when HDMI returned. The session
stayed locked with nothing drawn, so HDMI and VNC were black and clicks did
nothing. The displays were on (`dpmsStatus: 1`) and `hyprctl layers` showed
nothing on the overlay layer.

**Check.** While the screen is black and locked:

```sh
quickshell log --pid "$(pgrep -o -f 'quickshell -p .*/lock_shell.qml')" | grep 'no outputs'
hyprctl getoption misc:allow_session_lock_restore   # must be true for the fix
```

**One-off recovery.** Restart only the lock client. `lock.sh` relaunches it,
and the new client takes over the same lock, so the session never unlocks:

```sh
pkill -o -f 'quickshell -p .*/lock_shell.qml'
```

This brought the lock screen back on 2026-11-08.

**Apply.** A watchdog in the style of `wayvnc-watchdog` follows Hyprland
`monitoradded` events, with a 60 s fallback check. When the lock client is
running, a real output exists, and the client's log contains the placeholder
line, it kills the client so `lock.sh` relaunches it. A client started with
outputs present never logs that line, so the watchdog does not loop.

```sh
install -Dm755 fixes/lock/lock-surface-watchdog.sh ~/.local/bin/lock-surface-watchdog
install -Dm644 fixes/lock/lock-surface-watchdog.service ~/.config/systemd/user/lock-surface-watchdog.service
systemctl --user daemon-reload && systemctl --user enable --now lock-surface-watchdog
```

Not yet tested end to end. To test: lock, sleep or unplug the monitor
(nothing else connected), bring it back, and within about 3 s the lock screen
should appear. `journalctl --user -u lock-surface-watchdog` logs each restart.

**Undo.** `systemctl --user disable --now lock-surface-watchdog`, then remove
the two installed files.

## 18. Docked suspend on monitor sleep

**Problem.** On 2026-11-09 the laptop was docked (lid shut, HDMI and power
connected) and locked. Over SSH and VNC it seemed frozen. Opening the lid
brought SSH back, but the laptop panel was black with only a cursor. The
laptop had not frozen: it had **suspended**. The timeline, from the journal
and the Hyprland log:

1. 15:16:59 the idle step turned off the screens (`ryoku-idle output-off`).
   eDP-1 was already off in clamshell, so HDMI-A-1 now had no signal.
2. Around 8 minutes later the BenQ went into deep standby and **dropped its
   HDMI hot-plug line**, so `/sys/class/drm/card1-HDMI-A-1/status` read
   `disconnected`. The monitor does the same when it switches input to the
   MacBook (the fix 17 trigger).
3. 15:25:12 the stock `ryoku-clamshell` daemon re-checked on the DRM udev
   event, saw "lid shut, no external display", and logged `clamshell condition
   absent with the lid shut; requesting secure suspend`. `PM: suspend entry
   (s2idle)` followed.
4. Hyprland also re-enabled eDP-1 when HDMI dropped, because no output was
   left. When the lid opened (15:42:10), the lock client had a surface on
   HDMI but **none on eDP-1**, and logged nothing about it. Hyprland drew
   eDP-1 as pure black with the cursor on top. Fix 17's watchdog only looked
   for the "no outputs" log line, so it did nothing.

The Hyprland log showed the same HDMI drop four times in one session. The
first three lined up with the fix 17 watchdog restarts; this was the first
time the drop landed while the daemon was evaluating with the lid shut. Fix 2
would have prevented the suspend, but it was no longer installed: `ryoku
doctor` (run by `ryoku update`) deletes any file in `~/.local/bin` that
shadows a packaged command, and the update at 14:39 on 2026-11-07 also
rewrote `ryoku-clamshell.service` and removed the drop-in.

**Check.**

```sh
journalctl -b | grep -E 'clamshell condition absent|PM: suspend entry'
grep -c 'Connector HDMI-A-1 disconnected' "$(ls -t $XDG_RUNTIME_DIR/hypr/*/hyprland.log | head -1)"
systemctl --user cat ryoku-clamshell | grep ExecStart   # /usr/bin/... = fix 2/18 not active
```

**Apply.**

1. Clamshell policy (fix 2, made durable):

   ```sh
   bash fixes/clamshell/install.sh
   ```

   This installs the wrapper to `~/.local/lib/ryoku-fixes/bin/ryoku-clamshell`
   (out of `ryoku doctor`'s reach) and the `ac-awake.conf` drop-in for the
   daemon. It also adds a `clamshell-ac-awake` block to
   `~/.config/hypr/user.lua` that puts that directory first in Hyprland's
   PATH, so the lid binds and `lid sync` (run on every config reload) use the
   same policy. On every Hyprland start or reload the block checks that the
   wrapper and drop-in still exist, and raises a critical notification if an
   update removed them. With the fix, a lid shut on AC never suspends, whatever
   the monitor's hot-plug line says. On battery, or when AC is unplugged with
   the lid shut, the laptop still locks and suspends.

2. Lock surfaces (fix 17, extended): `lock-surface-watchdog.sh` now also
   captures each live output with `grim` while locked. An output whose frame
   is exactly black on two captures 5 s apart has no lock surface (every lock
   theme draws text), so the watchdog restarts the client. Restarts are limited
   to one every 120 s, and at most 3 in a row until the next `monitoradded`
   event. Re-install it as in fix 17:

   ```sh
   install -Dm755 fixes/lock/lock-surface-watchdog.sh ~/.local/bin/lock-surface-watchdog
   systemctl --user restart lock-surface-watchdog
   ```

**Verified 2026-11-09.** After `install.sh`, the daemon runs the wrapper
(`journalctl --user -u ryoku-clamshell` logs `AC-awake policy active`), and
`ryoku-clamshell` resolves to the wrapper for processes Hyprland spawns.
With a fake DRM directory showing HDMI disconnected on AC, the stock policy
returns "not wanted" (suspend) and the wrapper returns "wanted" (stay awake).
The new watchdog, started while eDP-1 was black, logged `no lock surface on
eDP-1; restarting it` within 6 s, and both outputs then showed the lock screen
with the session still locked. Not yet seen end to end: an overnight docked
session with the monitor sleeping.

**Undo.** `bash fixes/clamshell/install.sh --uninstall`. For the watchdog,
re-install the previous `lock-surface-watchdog.sh` from git.

## 19. Lid suspends on the login screen

**Problem.** Fix 18 only applies inside a session: the `ryoku-clamshell`
daemon holds logind's `handle-lid-switch` inhibitor and applies the AC-awake
policy. On the login screen, after logout, and during boot there is no daemon,
so logind decides alone. Ryoku's `/etc/systemd/logind.conf.d/10-ryoku-lid.conf`
sets `HandleLidSwitchExternalPower=suspend`, so shutting the lid on AC there
suspends the laptop.

**Check.** `systemd-analyze cat-config systemd/logind.conf | grep LidSwitchExternalPower`.
The last value listed wins; `suspend` means the bug is still there.

**Apply.** `bash fixes/clamshell/install.sh` (asks for sudo). It installs
`clamshell/logind-ac-awake.conf` as
`/etc/systemd/logind.conf.d/20-ryoku-fixes-lid-ac.conf`, which sorts after
Ryoku's file and sets `HandleLidSwitchExternalPower=ignore`, then sends logind
`SIGHUP` to reload its config without ending sessions. On battery, logind still
suspends on lid close. Inside a session nothing changes, because the
inhibitor still overrides logind. The file is not owned by any package, so
`ryoku update` leaves it alone.

**Undo.** `bash fixes/clamshell/install.sh --uninstall` removes it with the
rest of the clamshell fix.

## 20. Kitty stays dark

**Problem.** In light mode Ryoku's matugen pass renders kitty's palette light
(`~/.config/kitty/current-theme.conf`). Kitty should keep the dark palette.

**Apply.** `bash fixes/kitty/install.sh`. Ryoku's `~/.cache/ryoku/matugen-carrier.json`
keeps the dark variant of every colour, so `kitty-dark.sh` writes those to
`~/.config/kitty/user.conf` (included last by `kitty.conf`, so it wins) and
signals running kitties to reload. A user path unit re-runs it whenever
`current-theme.conf` changes, so the palette still follows the wallpaper. It
refuses to overwrite a `user.conf` it did not write.

**Undo.** `bash fixes/kitty/install.sh --uninstall`.

## 21. Files in OpenXplorer

**Problem.** OpenXplorer (Flatpak `io.winspace.Development`) is the default
file manager for `inode/directory`, but several entry points bypass that
default. RyoVM's server FILES button runs `nautilus sftp://…` directly
(`ryovm/Singletons/Remotes.qml`, `openFiles`). No app is set for
`x-scheme-handler/sftp`, so `xdg-open sftp://…` has nowhere to go. Caelestia's
recording folder button uses `general.apps.explorer`, which defaults to
Thunar, and Thunar isn't installed.

**Check.**

```sh
grep -n '"nautilus", "sftp://"' /usr/share/ryoku/config/quickshell/ryovm/Singletons/Remotes.qml
xdg-mime query default x-scheme-handler/sftp
```

A match from the first command, or an empty second line, means the fix is
needed.

**Apply.**

```sh
install -Dm755 fixes/openxplorer/openxplorer-window ~/.local/bin/openxplorer-window
sed '0,/^Exec=/s|^Exec=.*|Exec='"$HOME"'/.local/bin/openxplorer-window %U|' \
    ~/.local/share/flatpak/exports/share/applications/io.winspace.Development.desktop \
    > ~/.local/share/applications/io.winspace.Development.desktop
xdg-mime default io.winspace.Development.desktop inode/directory inode/mount-point \
    x-scheme-handler/sftp x-scheme-handler/ftp x-scheme-handler/smb
bash fixes/quickshell/ryovm-files-apply.sh
ryoku-hub desktop save "$(ryoku-hub desktop get | jq -c --arg c "$HOME/.local/bin/openxplorer-window" '.desktop.apps.files = $c')"
jq --arg c "$HOME/.local/bin/openxplorer-window" '.general.apps.explorer = [$c]' \
    ~/.config/caelestia/shell.json > /tmp/shell.json && mv /tmp/shell.json ~/.config/caelestia/shell.json
```

**Why a launcher.** A second launch of OpenXplorer hands its location to the
running instance, which reuses its last window wherever that window is, and
doesn't ask the compositor for focus. It looks as if nothing opened.
`openxplorer-window` always passes `--new-window`, so the window opens on the
current workspace with focus. A file argument opens its folder; `--select`
would reuse the last window again. The desktop override in
`~/.local/share/applications` keeps the Flatpak's ID, so the MIME defaults and
OpenXplorer's own default check still match. It shadows the exported file, so
re-run the `sed` line if a Flatpak update changes the launcher. Super+E
(`ryoku-app files`) and Caelestia's recorder folder button call the launcher
directly.

**Passwords.** OpenXplorer can't answer gvfs password prompts. A server that
needs a password and isn't mounted yet shows "This location is unavailable";
key-based servers mount fine. So for `sftp://`, `ssh://`, `ftp://` and
`smb://` locations the launcher mounts first with `gio mount`. That has to run
under a pty, because without a terminal gvfs never finishes the login. The
keyring's saved password is tried first, then a zenity password dialog.

A login nobody answers leaves gvfs's `ssh` orphaned (reparented to
`systemd --user`) while it still owns the `-oControlMaster=auto` socket in
`$XDG_RUNTIME_DIR/gvfsd-sftp/`. Every later mount of that host queues behind it
and fails with "Timed out when logging in" after about 40s. Before mounting,
the launcher kills gvfs ssh processes for the host whose parent is no longer
`gvfsd-sftp`.

The `ryovm-files-apply.sh` script regenerates a `user_edits` fork of
`Remotes.qml` from the shipped file and changes `nautilus` to `xdg-open`, so
FILES follows the sftp default. The launcher mounts the location before OpenXplorer opens it. Re-run the script after a Ryoku update that changes
`Remotes.qml`; it exits early if the shipped file no longer hardcodes Nautilus.
Then reopen RyoVM.

OpenXplorer already owns `org.freedesktop.FileManager1`, so "show in folder"
from browsers and other apps lands there.

A server whose key is set only on its `~/.ssh/config` alias still fails with
"Permission denied" when FILES runs, in any file manager. RyoVM passes the
host's IP, and the alias's `IdentityFile` doesn't apply to it. Add the IP to
that `Host` line, e.g. `Host AWS_Server 35.154.33.183`.

**Undo.** `bash fixes/quickshell/ryovm-files-apply.sh --uninstall`, delete
`~/.local/share/applications/io.winspace.Development.desktop` and
`~/.local/bin/openxplorer-window`, restore `~/.config/mimeapps.list`, drop
`general.apps.explorer` from `shell.json`, and pick another Files app in
Default Apps.

## 22. Lid shut in a bag stays awake

**Problem.** With the lid shut on battery, the laptop stayed on in a bag for
hours, hot, fans running. Keep Awake is not the cause: `ryoku-cmd-caffeine`
holds an idle-only inhibitor, and lid sleep still goes through. The lid did
ask for sleep. On 2026-12-15 at 17:01:50, AC was unplugged with the lid shut and
`ryoku-clamshell` requested a secure suspend. The kernel then refused it 4 times
in 80s (`Freezing user space processes failed … 1 tasks refusing to freeze`,
`Device or resource busy`). The stuck task was `dario-backup`'s `mkdir`, waiting
on the rclone OneDrive mount (fix 9). systemd gave up, and `ryoku-clamshell`
counts an accepted suspend request as done, so nothing tried again. 2026-12-14
16:06 failed the same way.

**Check.**

```sh
journalctl -k | grep -A3 "refusing to freeze"
journalctl -u systemd-suspend | grep "Device or resource busy"
```

**Apply.** First apply fix 9 (with the dario-backup drop-in), which removes the
known blocker. Then install the guard for any blocker that is still unknown:

```sh
bash fixes/clamshell/install.sh
```

`ryoku-lid-guard@$USER.service` runs as root. Every 15s it checks the lid and
the power supply, and it counts only **awake** time with the lid shut on
battery. A wall-clock jump between ticks means the laptop slept, and that resets
the count; so do an open lid or AC power. It then escalates:

| Awake, lid shut on battery | Action |
|---|---|
| 60s | SIGKILL tasks in D state on a FUSE wait, then `ryoku-shell suspend` (secure: locks first) |
| 180s | kill them again, lock, `systemctl hibernate -i` (swapfile `resume_offset=533760`) |
| 360s | `systemctl poweroff -i` |

Fix 18's AC-awake policy is untouched: with the lid shut on AC, the laptop stays
awake.

Test without sleeping by pointing the guard at fake sysfs files:

```sh
RYOKU_LID_STATE_GLOB=/tmp/t/lid/*/state RYOKU_POWER_SUPPLY_DIR=/tmp/t/ps \
RYOKU_GUARD_INTERVAL=1 RYOKU_GUARD_STEP1=2 RYOKU_GUARD_STEP2=4 RYOKU_GUARD_STEP3=6 \
RYOKU_GUARD_DRY_RUN=1 RYOKU_GUARD_TICKS=7 fixes/clamshell/ryoku-lid-guard $USER
```

After a real event, `journalctl -u ryoku-lid-guard@$USER` shows each step it took.

**Undo.** `bash fixes/clamshell/install.sh --uninstall` removes the guard
together with the rest of the clamshell fixes, or run
`sudo systemctl disable --now ryoku-lid-guard@$USER` and delete
`/etc/systemd/system/ryoku-lid-guard@.service` and
`/usr/local/lib/ryoku-fixes/ryoku-lid-guard`.
