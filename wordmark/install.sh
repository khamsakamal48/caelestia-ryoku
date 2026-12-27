#!/usr/bin/env bash
# Replace the RYOKU wordmark with KAMAL on the boot splash (the disk-unlock
# screen) and on the shell-reload cover. Safe to re-run; run as your normal
# user inside the Ryoku session (sudo is used for the boot splash).
#
#   wordmark/install.sh              install / update
#   wordmark/install.sh --no-splash  only the shell-reload cover (Macs: the boot
#                                    image belongs to Aurora)
#   wordmark/install.sh --uninstall  back to Ryoku's own wordmark
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BRAND=${XDG_CONFIG_HOME:-$HOME/.config}/ryoku/brand.json
THEMES=/usr/share/plymouth/themes
BASE=ryoku            # Ryoku's shipped plymouth theme, copied at install time
THEME=ryoku-kamal
LOGO=$HERE/kamal-logo.png
COVER=$HERE/kamal-reload.webp

warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }

current_theme() { sed -n 's/^Theme=//p' /etc/plymouth/plymouthd.conf 2>/dev/null | tail -1; }

# Write the reload-cover descriptor (JSON from `ryoku-hub reload-cover import`,
# or "" to clear) into brand.json, the same key Ryoku Hub > Desktop > General >
# Reload cover writes. The other brand keys are kept.
set_cover() {
    python3 -I - "$BRAND" "$1" <<'PY'
import json, os, sys
path, desc = sys.argv[1], sys.argv[2]
try:
    with open(path) as f:
        data = json.load(f)
except FileNotFoundError:
    data = {}
if desc:
    data["reloadCover"] = {**json.loads(desc), "enabled": True}
else:
    data.pop("reloadCover", None)
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path + ".tmp", "w") as f:
    json.dump(data, f, indent=4)
    f.write("\n")
os.replace(path + ".tmp", path)
PY
}

if [[ ${1:-} == --uninstall ]]; then
    set_cover ""
    if [[ $(current_theme) == "$THEME" ]]; then
        sudo plymouth-set-default-theme "$BASE"
        sudo limine-mkinitcpio
    fi
    sudo rm -rf "${THEMES:?}/$THEME" /etc/pacman.d/hooks/zz-kamal-plymouth.hook /usr/local/lib/kamal/plymouth-reassert
    echo "removed: Ryoku's own wordmark is back (boot splash and shell reload)"
    exit 0
fi

# --- shell-reload cover ------------------------------------------------------
# The import stores the file under a sha256 name, so an unchanged cover that is
# already in place is left alone. Never run `ryoku-hub reload-cover prune`
# here: it also deletes the cover that is in use.
want=$(sha256sum "$COVER" | cut -d' ' -f1)
have=$(python3 -Ic 'import json,sys; print(json.load(open(sys.argv[1])).get("reloadCover",{}).get("path",""))' "$BRAND" 2>/dev/null || true)
if [[ $have == */$want.* && -f $have ]]; then
    echo "shell-reload cover is up to date"
else
    set_cover "$(ryoku-hub reload-cover import "$COVER")"
    echo "shell-reload cover set (shows on the next shell reload)"
fi

[[ ${1:-} == --no-splash ]] && exit 0

# --- boot splash -------------------------------------------------------------
if [[ ! -d $THEMES/$BASE ]]; then
    warn "$THEMES/$BASE not found; skipping the boot splash"
    exit 0
fi
# Ryoku's upgrade scriptlet (ryoku-boot-apply) resets the splash to `ryoku`
# every update; this pacman hook puts ryoku-kamal back afterwards.
if ! cmp -s "$HERE/zz-kamal-plymouth.hook" /etc/pacman.d/hooks/zz-kamal-plymouth.hook \
   || ! cmp -s "$HERE/reassert.sh" /usr/local/lib/kamal/plymouth-reassert; then
    sudo install -Dm644 "$HERE/zz-kamal-plymouth.hook" /etc/pacman.d/hooks/zz-kamal-plymouth.hook
    sudo install -Dm755 "$HERE/reassert.sh" /usr/local/lib/kamal/plymouth-reassert
    echo "installed the pacman hook that keeps the KAMAL splash across Ryoku updates"
fi
# Build the theme from Ryoku's current one so its script updates carry over.
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -r "$THEMES/$BASE" "$stage/$THEME"
cp "$LOGO" "$stage/$THEME/logo.png"
mv "$stage/$THEME/$BASE.plymouth" "$stage/$THEME/$THEME.plymouth"
mv "$stage/$THEME/$BASE.script" "$stage/$THEME/$THEME.script"
sed -i -e "s/^Name=.*/Name=Ryoku Kamal/" \
       -e "s#$THEMES/$BASE/$BASE.script#$THEMES/$THEME/$THEME.script#" \
       -e "s#^ImageDir=$THEMES/$BASE\$#ImageDir=$THEMES/$THEME#" \
       "$stage/$THEME/$THEME.plymouth"

if diff -rq "$stage/$THEME" "$THEMES/$THEME" >/dev/null 2>&1 && [[ $(current_theme) == "$THEME" ]]; then
    echo "boot splash is up to date"
    exit 0
fi
sudo rm -rf "${THEMES:?}/$THEME"
sudo cp -r "$stage/$THEME" "$THEMES/$THEME"
sudo chown -R root:root "$THEMES/$THEME"
sudo chmod -R u=rwX,go=rX "$THEMES/$THEME"
sudo plymouth-set-default-theme "$THEME"
# Rebuild the boot image so the splash in the initramfs is the new one.
if command -v limine-mkinitcpio >/dev/null; then
    sudo limine-mkinitcpio
else
    sudo mkinitcpio -P
fi
echo "boot splash set (shows from the next boot)"
