#!/usr/bin/env bash
# Use the account picture (~/.face) as the Fastfetch emblem: a cream duotone
# portrait ringed in Ryoku red, built by fastfetch/portrait.py. The image is
# generated here and never committed, so a new account picture is picked up on
# the next run. Safe to re-run; run as your normal user.
#
#   fastfetch/install.sh              install / update
#   fastfetch/install.sh --uninstall  back to Ryoku's emblem
#
# The PNG lands in <Pictures>/ryoemblems, the folder Ryoku Hub > Fastfetch lists
# in its emblem picker, so it shows there as KAMAL next to Ryoku's own marks.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
FACE=${FACE:-$HOME/.face}
PICS=$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")
OUT=$PICS/ryoemblems/kamal.png
# The Hub writes sources with a leading ~ so the config stays portable.
SRC=${OUT/#$HOME/\~}
RYOKU_EMBLEM="~/.local/share/ryoku/assets/brand/fastfetch-emblem.png"

warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }

current_source() {
    ryoku-hub fastfetch get | python3 -Ic 'import json,sys; print(json.load(sys.stdin)["logo"]["source"])'
}

# Point the emblem at $1 through the Hub's own model, the same write
# Ryoku Hub > Fastfetch > Emblem makes; the rest of the readout is kept.
set_source() {
    local model
    model=$(ryoku-hub fastfetch get | python3 -Ic '
import json, sys
m = json.load(sys.stdin)
m["logo"].update(kind="image", source=sys.argv[1], dither=False)
print(json.dumps(m))' "$1")
    ryoku-hub fastfetch save "$model" >/dev/null
}

if [[ ${1:-} == --uninstall ]]; then
    if [[ $(current_source) == "$SRC" ]]; then
        set_source "$RYOKU_EMBLEM"
    fi
    rm -f "$OUT"
    echo "removed: Fastfetch shows Ryoku's emblem again"
    exit 0
fi

if [[ ! -f $FACE ]]; then
    warn "$FACE not found; set an account picture first. Skipping the Fastfetch emblem"
    exit 0
fi
python3 -I "$HERE/portrait.py" "$FACE" "$OUT" >/dev/null
if [[ $(current_source) == "$SRC" ]]; then
    echo "Fastfetch emblem refreshed from $FACE"
else
    set_source "$SRC"
    echo "Fastfetch emblem set to your portrait (shows on the next fastfetch)"
fi
