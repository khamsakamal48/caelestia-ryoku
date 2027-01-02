#!/usr/bin/env bash
# Omarchy's own apps on Ryoku, in the wallpaper's colours. Re-run to update.
#   ./install.sh              add Omarchy's package repo and install the apps
#   ./install.sh --uninstall  remove the apps, the repo and the colour sync
set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

apps=(omacalc monologue omawrite gliff signed omaview disktree-bin)
calendar=(gnome-calendar gnome-online-accounts-gtk)   # Omarchy has no calendar app
key=40DFB630FF42BCFFB047046CF0134EE680CAC571          # Omarchy <pkgs@omarchy.org>
conf=/etc/pacman.conf
units=${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user
theme=$HOME/.local/state/omarchy/current/theme   # the apps hard-code this path

if [[ ${1:-} == --uninstall ]]; then
    mapfile -t have < <(pacman -Qq "${apps[@]}" "${calendar[@]}" omarchy-keyring 2>/dev/null)
    ((${#have[@]})) && sudo pacman -Rns "${have[@]}"
    sudo sed -i '/^# >>> omarchy apps >>>$/,/^# <<< omarchy apps <<<$/d' "$conf"
    if [[ -e $units/omarchy-colors.path ]]; then
        systemctl --user disable --now omarchy-colors.path
        rm -f "$units"/omarchy-colors.{path,service} "$theme/colors.toml"
        rmdir --ignore-fail-on-non-empty "$theme"
        systemctl --user daemon-reload
    fi
    echo "removed"
    exit 0
fi

if ! pacman-conf --repo-list | grep -qx omarchy; then
    sudo pacman-key --recv-keys "$key" --keyserver keys.openpgp.org
    sudo pacman-key --lsign-key "$key"
    # Last, so Aurora's and Ryoku's builds win: Omarchy also ships Hyprland, Quickshell and a kernel.
    sudo tee -a "$conf" >/dev/null <<'REPO'

# >>> omarchy apps >>>
[omarchy]
SigLevel = Required DatabaseOptional
Server = https://pkgs.omarchy.org/stable/$arch
# <<< omarchy apps <<<
REPO
fi
# -Syu, not -Sy: Arch does not support installing onto a half-updated system.
sudo pacman -Syu --needed omarchy-keyring "${apps[@]}" "${calendar[@]}"

# Ryoku already renders the wallpaper palette in Omarchy's format; hand it over.
if [[ -e $theme && ! -e $units/omarchy-colors.path ]]; then
    echo "kept the Omarchy theme already in $theme"
else
    mkdir -p "$theme"
    install -Dm644 -t "$units" "$HERE"/omarchy-colors.{path,service}
    systemctl --user daemon-reload
    systemctl --user enable --now omarchy-colors.path
    systemctl --user start omarchy-colors.service
fi
echo "installed: open them from the launcher"
