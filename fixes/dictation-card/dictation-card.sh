#!/usr/bin/env bash
# dictation-card.sh -- open Ryoku's voice typing card in the top right corner
# when it cannot find the text field, instead of on top of Caelestia's bar.
# Run by dictation-card.path after Ryoku replaces its shell files.
#   dictation-card.sh [--undo]
set -euo pipefail

QML="${DICTATION_QML:-${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/shell/modules/dictation/DictationSurface.qml}"
[[ -f $QML ]] || { echo "dictation-card: $QML not found" >&2; exit 1; }

tmp=$(mktemp "$QML.XXXXXX")
trap 'rm -f "$tmp"' EXIT
cp -p "$QML" "$tmp"
python3 -I - "$tmp" "${1:-}" <<'PY'
import sys
path, undo = sys.argv[1], sys.argv[2] == "--undo"
old = "left: root.place ? root.place.left : Math.round(24 * root.s)\n"
new = "left: root.place ? root.place.left : Math.round((root.screen?.width ?? 0) - root.implicitWidth - 24 * root.s)\n"
text = open(path).read()
if text.count(old) + text.count(new) != 1:
    sys.exit("dictation-card: Ryoku changed the card's position line; leaving it alone")
open(path, "w").write(text.replace(new, old) if undo else text.replace(old, new))
PY
cmp -s "$tmp" "$QML" || mv "$tmp" "$QML"
