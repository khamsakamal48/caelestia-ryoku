#!/usr/bin/env bash
# Fix 31: Wispr Flow's status pill no longer blurs the wallpaper on empty workspaces.
#   ./install.sh              install and apply now
#   ./install.sh --uninstall  remove it and restore Ryoku's window count
set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/lib/ryoku-fixes/bin/wispr-blur"
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

if [[ ${1:-} == --uninstall ]]; then
    systemctl --user disable --now wispr-blur.path 2>/dev/null || true
    "$HERE/wispr-blur.sh" --undo || true
    rm -f "$UNITS/wispr-blur.path" "$UNITS/wispr-blur.service" "$BIN"
    systemctl --user daemon-reload
    echo "removed"
    exit 0
fi

install -Dm755 "$HERE/wispr-blur.sh" "$BIN"
install -Dm644 -t "$UNITS" "$HERE/wispr-blur.path" "$HERE/wispr-blur.service"
systemctl --user daemon-reload
"$BIN"
systemctl --user enable --now wispr-blur.path
echo "installed: run 'ryoku reload' if the wallpaper is still blurry"
