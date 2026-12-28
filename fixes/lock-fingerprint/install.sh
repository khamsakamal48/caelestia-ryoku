#!/usr/bin/env bash
# Fix 29: the lock screen's fingerprint prompt sits in the bottom right corner.
#   ./install.sh              install and apply now
#   ./install.sh --uninstall  remove it and restore Ryoku's position
set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/lib/ryoku-fixes/bin/lock-fingerprint"
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

if [[ ${1:-} == --uninstall ]]; then
    systemctl --user disable --now lock-fingerprint.path 2>/dev/null || true
    "$HERE/lock-fingerprint.sh" --undo || true
    rm -f "$UNITS/lock-fingerprint.path" "$UNITS/lock-fingerprint.service" "$BIN"
    systemctl --user daemon-reload
    echo "removed"
    exit 0
fi

install -Dm755 "$HERE/lock-fingerprint.sh" "$BIN"
install -Dm644 -t "$UNITS" "$HERE/lock-fingerprint.path" "$HERE/lock-fingerprint.service"
systemctl --user daemon-reload
"$BIN"
systemctl --user enable --now lock-fingerprint.path
echo "installed: the fingerprint prompt sits near the bottom"
