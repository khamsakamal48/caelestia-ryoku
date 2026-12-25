#!/usr/bin/env bash
# Wireless display (Miracast): the helper behind the utilities panel's card and
# Super+Shift+K. Safe to re-run; run as your normal user.
#
#   cast/install.sh              install / update
#   cast/install.sh --uninstall  remove the helper (FluxCast and the Wi-Fi
#                                backend stay; see README.md to undo those)
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BIN=$HOME/.local/bin/kamal-cast

if [[ ${1:-} == --uninstall ]]; then
    [[ -x $BIN ]] && "$BIN" stop
    rm -f "$BIN"
    echo "removed $BIN"
    exit 0
fi

install -Dm755 "$HERE/kamal-cast" "$BIN"
echo "installed $BIN"

if ! pacman -Qq fluxcast >/dev/null 2>&1; then
    echo "FluxCast does the casting and is not installed: yay -S fluxcast"
fi
# NetworkManager can find displays through iwd but not connect to them, so
# casting needs wpa_supplicant. Never switch without asking: Wi-Fi drops.
if [[ $(ryoku-wifi-backend get 2>/dev/null) == iwd ]]; then
    r=n
    [[ -t 0 ]] && read -r -p "Casting needs the wpa_supplicant Wi-Fi backend. Switch now? Wi-Fi drops for a few seconds [y/N] " r
    if [[ $r == [yY]* ]]; then
        pkexec /usr/bin/ryoku-wifi-backend wpa_supplicant
    else
        echo "Wi-Fi backend left on iwd: casting stays off until you change it in Ryoku Settings > Wi-Fi & internet"
    fi
fi
