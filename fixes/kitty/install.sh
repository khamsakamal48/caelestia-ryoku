#!/usr/bin/env bash
# Fix 20: kitty keeps the dark palette in light mode, and fish follows kitty.
#   ./install.sh              install and apply now
#   ./install.sh --uninstall  remove it and fall back to current-theme.conf
set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/lib/ryoku-fixes/bin/kitty-dark"
UNITS="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
USERCONF="${XDG_CONFIG_HOME:-$HOME/.config}/kitty/user.conf"
USERFISH="${XDG_CONFIG_HOME:-$HOME/.config}/fish/user.fish"

if [[ ${1:-} == --uninstall ]]; then
    systemctl --user disable --now kitty-dark.path 2>/dev/null || true
    rm -f "$UNITS/kitty-dark.path" "$UNITS/kitty-dark.service" "$BIN"
    grep -qF "managed by caelestia-ryoku fixes/kitty" "$USERCONF" 2>/dev/null && rm -f "$USERCONF"
    grep -qF "managed by caelestia-ryoku fixes/kitty" "$USERFISH" 2>/dev/null && rm -f "$USERFISH"
    systemctl --user daemon-reload
    pkill -USR1 -x kitty || true
    echo "removed"
    exit 0
fi

install -Dm755 "$HERE/kitty-dark.sh" "$BIN"
install -Dm644 "$HERE/kitty-dark.path" "$UNITS/kitty-dark.path"
install -Dm644 "$HERE/kitty-dark.service" "$UNITS/kitty-dark.service"
if [[ -e $USERFISH ]] && ! grep -qF "managed by caelestia-ryoku fixes/kitty" "$USERFISH"; then
    echo "kitty: $USERFISH is not ours; leaving it alone (typed text may be unreadable in light mode)" >&2
else
    install -Dm644 "$HERE/user.fish" "$USERFISH"
fi
systemctl --user daemon-reload
"$BIN"
systemctl --user enable --now kitty-dark.path
echo "installed: kitty stays dark in light mode"
