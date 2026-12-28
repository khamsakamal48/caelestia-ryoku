#!/usr/bin/env bash
# lock-fingerprint.sh -- draw Ryoku's fingerprint prompt in the bottom right
# corner, near a MacBook's Touch ID key, in the lock theme's text colour.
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
# What this script wrote before the prompt moved to the corner; put back first.
previous = [
    ("y: parent.height * 0.60", "y: parent.height * 0.895"),
    ("anchors.top: fpScan.bottom", "anchors.bottom: fpScan.top"),
    ("anchors.topMargin: Math.round(fpScan.sizePx * 0.18)",
     "anchors.bottomMargin: Math.round(fpScan.sizePx * 0.18)"),
]
# (Ryoku's text, ours). The corner sizes fit the margin under the login panel of
# the Orbital theme: 80/768 of the screen height, below it and to its right.
edits = [
    # A theme that names its text colour lends it to the prompt.
    ("""            onLoaded: {
                if (item.clock24h !== undefined)
""", """            onLoaded: {
                shellRoot.fpSkin = item.mainText !== undefined ? item : null;
                if (item.clock24h !== undefined)
"""),
    ("""    property color fpAccent: "#ffb59b"
    FileView {
""", """    property color fpAccent: "#ffb59b"
    property var fpSkin: null
    readonly property color fpColor: fpSkin ? fpSkin.mainText : fpAccent
    FileView {
"""),
    ("""                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.60
                sizePx: Math.round(Math.min(parent.width, parent.height) * 0.10)
                accent: shellRoot.fpAccent
""", """                anchors.right: parent.right
                anchors.rightMargin: Math.round(parent.height * 0.104)
                y: Math.round(parent.height * 0.9155)
                sizePx: Math.round(Math.min(parent.width, parent.height) * 0.065)
                accent: shellRoot.fpColor
                ink: shellRoot.fpSkin ? shellRoot.fpColor : "#efe3dd"
"""),
    ("""                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: fpScan.bottom
                anchors.topMargin: Math.round(fpScan.sizePx * 0.18)
                font.pixelSize: Math.round(fpScan.sizePx * 0.18)
                color: ov.unavailable ? shellRoot.fpAccent : (ov.ph === "fail" ? "#e0806f" : shellRoot.fpAccent)
                opacity: (ov.unavailable || ov.ph === "scanning" || ov.ph === "success" || ov.ph === "fail") ? 0.92 : 0
""", """                anchors.right: fpScan.left
                anchors.rightMargin: Math.round(fpScan.sizePx * 0.18)
                anchors.verticalCenter: fpScan.verticalCenter
                font.pixelSize: Math.round(fpScan.sizePx * 0.25)
                color: ov.unavailable ? shellRoot.fpColor : (ov.ph === "fail" ? "#e0806f" : shellRoot.fpColor)
                // A theme with its own sensor line (fpHintText) already says the rest.
                opacity: (ov.unavailable || (shellRoot.fpSkin?.fpHintText === undefined && (ov.ph === "scanning" || ov.ph === "success" || ov.ph === "fail"))) ? 0.92 : 0
"""),
]
text = open(path).read()
if previous[0][1] in text:
    for old, new in previous:
        text = text.replace(new, old)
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
