#!/usr/bin/env bash
# lock-fingerprint.sh -- draw Ryoku's fingerprint prompt at the bottom edge,
# with its status text above the icon so the text stays on screen.
# Run by lock-fingerprint.path after Ryoku replaces its lock screen files.
#   lock-fingerprint.sh [--undo]
set -euo pipefail

QML="${LOCK_QML:-$HOME/.local/share/quickshell-lockscreen/lock_shell.qml}"
[[ -f $QML ]] || { echo "lock-fingerprint: $QML not found" >&2; exit 1; }

tmp=$(mktemp "$QML.XXXXXX")
trap 'rm -f "$tmp"' EXIT
cp -p "$QML" "$tmp"
python3 -I - "$tmp" "${1:-}" <<'PY'
import sys
path, undo = sys.argv[1], sys.argv[2] == "--undo"
edits = [
    ("y: parent.height * 0.60", "y: parent.height * 0.895"),
    ("anchors.top: fpScan.bottom", "anchors.bottom: fpScan.top"),
    ("anchors.topMargin: Math.round(fpScan.sizePx * 0.18)",
     "anchors.bottomMargin: Math.round(fpScan.sizePx * 0.18)"),
]
text = open(path).read()
for old, new in edits:
    if undo:
        old, new = new, old
    if text.count(old) + text.count(new) != 1:
        sys.exit("lock-fingerprint: Ryoku changed the prompt's lines; leaving it alone")
    text = text.replace(old, new)
open(path, "w").write(text)
PY
cmp -s "$tmp" "$QML" && exit 0

# Quickshell reloads a changed file, so never edit it under a live lock.
while pgrep -u "$UID" -f '^([^ ]*/)?quickshell -p [^ ]*/lock_shell[.]qml' >/dev/null; do sleep 2; done
mv "$tmp" "$QML"
