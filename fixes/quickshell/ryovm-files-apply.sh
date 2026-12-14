#!/usr/bin/env bash
# Make RyoVM's server FILES button open the default file manager instead of a
# hardcoded nautilus. Regenerates the user_edits fork of Remotes.qml from the
# shipped file, so re-run it after a Ryoku update that changes Remotes.qml.
#
#   fixes/quickshell/ryovm-files-apply.sh              apply
#   fixes/quickshell/ryovm-files-apply.sh --uninstall  drop the fork
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
REL=quickshell/ryovm/Singletons/Remotes.qml
SHIPPED=/usr/share/ryoku/config/$REL
FORK=$CONFIG/ryoku/user_edits/$REL
LIVE=$CONFIG/$REL
PATCH=$HERE/ryovm-files-default-fm.patch

if [[ ${1:-} == --uninstall ]]; then
    rm -f "$FORK"
    install -m644 "$SHIPPED" "$LIVE"
    echo "fork removed; $LIVE restored from the shipped file"
    exit 0
fi

[[ -f $SHIPPED ]] || { echo "error: $SHIPPED missing (is ryoku-desktop installed?)" >&2; exit 1; }
if ! grep -q '"nautilus", "sftp://"' "$SHIPPED"; then
    echo "shipped Remotes.qml no longer hardcodes nautilus: fix not needed" >&2
    exit 0
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Singletons"
cp "$SHIPPED" "$tmp/Singletons/Remotes.qml"
patch -s -d "$tmp" -p1 < "$PATCH" || { echo "error: patch no longer applies; port it by hand" >&2; exit 1; }

install -Dm644 "$tmp/Singletons/Remotes.qml" "$FORK"
install -Dm644 "$tmp/Singletons/Remotes.qml" "$LIVE"
echo "RyoVM FILES now uses xdg-open; reopen RyoVM to load it"
