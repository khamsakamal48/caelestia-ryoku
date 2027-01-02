#!/usr/bin/env bash
# Fix 30: the voice typing card opens in the top right corner, off Caelestia's bar.
#   ./install.sh              install and apply now
#   ./install.sh --uninstall  remove it and restore Ryoku's position
set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/lib/ryoku-fixes/bin/dictation-card"
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

if [[ ${1:-} == --uninstall ]]; then
    systemctl --user disable --now dictation-card.path 2>/dev/null || true
    "$HERE/dictation-card.sh" --undo || true
    rm -f "$UNITS/dictation-card.path" "$UNITS/dictation-card.service" "$BIN"
    systemctl --user daemon-reload
    echo "removed"
    exit 0
fi

install -Dm755 "$HERE/dictation-card.sh" "$BIN"
install -Dm644 -t "$UNITS" "$HERE/dictation-card.path" "$HERE/dictation-card.service"
systemctl --user daemon-reload
"$BIN"
systemctl --user enable --now dictation-card.path
echo "installed: run 'ryoku reload' if the voice typing card still opens on the bar"
