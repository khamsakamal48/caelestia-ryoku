#!/usr/bin/env bash
# Install Caelestia (Kamal), the official Ryostore Caelestia subshell with this
# repo's layer on top, as Ryoku 2.x's shell, plus the KAMAL wordmark and the
# Fastfetch emblem. Safe to re-run; run it after pulling this repo or when the
# official Caelestia item updates.
#
#   ./install.sh              build, install / update and apply
#   ./install.sh --no-apply   install / update without switching the shell to it
#
# Run it as your normal user from inside a running Ryoku session.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
CONFIG=${XDG_CONFIG_HOME:-$HOME/.config}
STATE=${XDG_STATE_HOME:-$HOME/.local/state}
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
EDITS=$CONFIG/ryoku/user_edits
ITEM=kcaelestia
SOURCE_NAME=Kamal
SOURCE_ID=kamal
APPLY=1
[[ ${1:-} == --no-apply ]] && APPLY=0

step() { printf '\n\033[1;35m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
ask()  { local r; read -r -p "$1 [y/N] " r; [[ $r == [yY]* ]]; }

# --- preflight -------------------------------------------------------------
[[ $EUID -ne 0 ]] || die "run as your normal user, not root (sudo is used where needed)"
for c in pacman ryoku ryoku-shell ryoku-hub ryostore python3 git jq; do
    command -v "$c" >/dev/null || die "'$c' not found: this script is for Ryoku OS 2.x"
done
ver=$(pacman -Q ryoku 2>/dev/null | awk '{print $2}' | sed 's/^[0-9]*://')
[[ ${ver%%.*} -ge 2 ]] 2>/dev/null || die "Ryoku 2.0 or newer is required (found '${ver:-none}')"
[[ -S ${XDG_RUNTIME_DIR:-/tmp}/ryoku-shell.sock ]] \
    || die "Ryoku shell is not running: run this from inside your Ryoku desktop session"
[[ -f $HERE/build-subshell.py && -d $HERE/layer ]] || die "run install.sh from a full checkout of the repo"

# --- 1. packages (only what the layer and the extras still use) -------------
step "Installing packages"
need=(libqalculate ttf-material-symbols-variable ttf-cascadia-code-nerd python-pillow python-numpy)
missing=()
for p in "${need[@]}"; do pacman -Qq "$p" >/dev/null 2>&1 || missing+=("$p"); done
if ((${#missing[@]})); then
    sudo pacman -S --needed --noconfirm "${missing[@]}"
else
    echo "all present"
fi
# openvpn3 (AUR) backs the VPN quick toggle; optional.
pacman -Qq openvpn3 >/dev/null 2>&1 || warn "openvpn3 is not installed: the VPN toggle stays hidden until it is (yay -S openvpn3)"

# --- 2. build the item -------------------------------------------------------
step "Building the Caelestia (Kamal) store item"
python3 -I "$HERE/build-subshell.py"
version=$(jq -r '.subshells[0].version' "$HERE/store/subshells/registry.json")

# --- 3. carry 1.x settings over (once) ----------------------------------------
# The official port keeps its settings in ~/.config/ryoku/caelestia; 1.x used
# ~/.config/caelestia. The old folders stay as they are, as a backup.
step "Caelestia settings"
new_cfg=$CONFIG/ryoku/caelestia
new_state=$STATE/ryoku/caelestia
mkdir -p "$new_cfg" "$new_state"
old_cfg=$CONFIG/caelestia
if [[ -d $old_cfg && ! -e $new_cfg/shell.json && -f $old_cfg/shell.json ]]; then
    [[ -d $old_cfg/assets && ! -e $new_cfg/assets ]] && cp -r "$old_cfg/assets" "$new_cfg/assets"
    sed "s#$old_cfg/assets#$new_cfg/assets#g" "$old_cfg/shell.json" > "$new_cfg/shell.json"
    echo "copied shell.json and assets from $old_cfg"
fi
for f in breaks.json ai-usage.json; do
    if [[ -f $old_cfg/$f && ! -e $new_cfg/$f ]]; then
        cp -p "$old_cfg/$f" "$new_cfg/$f"; echo "copied $f"
    fi
done
for f in breaks.json displays.json; do
    if [[ -f $STATE/caelestia/$f && ! -e $new_state/$f ]]; then
        cp -p "$STATE/caelestia/$f" "$new_state/$f"; echo "copied state $f"
    fi
done
# First install, no 1.x settings: start from this repo's defaults.
for f in "$HERE"/config/caelestia/*.json; do
    dest=$new_cfg/$(basename "$f")
    [[ -e $dest ]] || { cp "$f" "$dest"; echo "wrote $dest"; }
done
[[ -f $new_cfg/ai-usage.json ]] && chmod 600 "$new_cfg/ai-usage.json"

# --- 4. the store source and the item --------------------------------------
step "Installing $ITEM $version from the $SOURCE_NAME store"
if ! ryostore sources list --json 2>/dev/null | jq -e --arg id "$SOURCE_ID" '.sources[] | select(.id == $id)' >/dev/null; then
    echo "Adding this checkout's store/ as a Ryostore source (Ryoku asks you to confirm a third-party source)."
    ryostore sources add "file://$HERE/store" --name "$SOURCE_NAME"
fi
# The official Caelestia item shares contribution ids (caelestia-launcher,
# -lock, -recording) with this one, so only one of them can be installed.
if [[ -d $DATA/ryoku/subshells/caelestia ]]; then
    echo "removing the official Caelestia item (this one replaces it)"
    ryostore remove subshells caelestia || warn "could not remove the official caelestia item"
fi
# The preset names Caelestia's launcher, lock screen, recording indicator and
# quick settings, so applying it drops the ones picked in Ryoku Settings
# (Spotlight, or Ryoku's own lock screen, say). On a re-run, note the picks and
# put them back afterwards; a first install takes the preset's.
launcher_json=$CONFIG/ryoku/launcher.json
shell_json=$CONFIG/ryoku/shell.json
launcher=
designs='{}'
if [[ $(jq -r '.subshell // empty' "$shell_json" 2>/dev/null) == "$ITEM" ]]; then
    designs=$(jq -c '.designs // {}' "$shell_json" 2>/dev/null) || designs='{}'
    launcher=$(jq -r '.variant // empty' "$launcher_json" 2>/dev/null) || launcher=
fi
ryostore install subshells "$ITEM" --source "$SOURCE_ID"

if ((APPLY)); then
    ryoku-shell shells apply "$ITEM" "$ITEM-default" || ryoku-shell barstyle "$ITEM"
    if [[ -n $launcher && $(jq -r '.variant // empty' "$launcher_json") != "$launcher" ]]; then
        # Same as the Settings page: save the pick, then commit it.
        tmp=$(mktemp "$launcher_json.XXXXXX")
        if jq --arg v "$launcher" '.variant = $v' "$launcher_json" > "$tmp" \
            && chmod 644 "$tmp" && mv "$tmp" "$launcher_json" && ryoku-shell shells commit; then
            echo "kept your launcher: $launcher"
        else
            rm -f "$tmp"
            warn "could not restore your launcher ($launcher); pick it in Ryoku Settings > Desktop > App launcher"
        fi
    fi
    # The other parts live in shell.json's designs. Write them under the lock
    # Ryoku's own writers take, so a settings change cannot be lost.
    if ! jq -e --argjson d "$designs" '(.designs // {}) as $now | $now + $d == $now' "$shell_json" >/dev/null; then
        tmp=$(mktemp "$shell_json.XXXXXX")
        if (
            flock 9
            jq --argjson d "$designs" '.designs = (.designs // {}) + $d' "$shell_json" > "$tmp" \
                && chmod 644 "$tmp" && mv "$tmp" "$shell_json"
        ) 9>>"$shell_json.lock" && ryoku-shell shells commit; then
            echo "kept your picked parts: $(jq -r 'to_entries | map("\(.key)=\(.value)") | join(", ")' <<<"$designs")"
        else
            rm -f "$tmp"
            warn "could not restore your picked parts; check Ryoku Settings > Lock screen, Quick settings and Notifications"
        fi
    fi
fi

# --- 5. Ryoku 1.x leftovers ---------------------------------------------------
step "Cleaning up the 1.x install"
# user_edits forks are full-file snapshots that shadow Ryoku's files; these
# belonged to the 1.x install and only break 2.x.
for rel in quickshell/shell/modules/sidebar/Sidebar.qml quickshell/shell/services/BarProducts.qml; do
    if [[ -e $EDITS/$rel ]]; then
        if [[ -e /usr/share/ryoku/config/$rel ]]; then
            ryoku reset "$rel" -y || warn "could not reset the $rel fork"
        else
            rm -f "$EDITS/$rel"; echo "removed orphan fork $rel"
        fi
    fi
    rm -f "$EDITS/$rel".new "$EDITS/$rel".new.orig "$EDITS/$rel".new.rej
done
# The old vendored bar style (content-hash dirs; keep fastfetch/) and its plugin build cache.
if [[ -d $DATA/caelestia-ryoku ]]; then
    find "$DATA/caelestia-ryoku" -mindepth 1 -maxdepth 1 -type d -regextype posix-extended \
        -regex '.*/[0-9a-f]{12,}' -exec rm -rf {} +
    rm -f "$DATA/caelestia-ryoku/caelestia-bar.previous"
fi
rm -rf "$CACHE/caelestia-ryoku/shell"
# The 1.x C++ plugin: unowned files in /usr/lib/qt6/qml/Caelestia. Nothing uses it now.
if [[ -d /usr/lib/qt6/qml/Caelestia ]] && ! pacman -Qqo /usr/lib/qt6/qml/Caelestia >/dev/null 2>&1; then
    if ask "Remove the old Caelestia C++ plugin (/usr/lib/qt6/qml/Caelestia, built by the 1.x install)?"; then
        sudo rm -rf /usr/lib/qt6/qml/Caelestia
    fi
fi
unused=()
for p in qt6-m3shapes-git libcava aubio ttf-rubik-vf; do
    pacman -Qq "$p" >/dev/null 2>&1 && unused+=("$p")
done
((${#unused[@]})) && echo "no longer needed (only the 1.x plugin used them): sudo pacman -Rns ${unused[*]}"

# --- 6. keybinds and the Zen player rule ---------------------------------------
# Super+Escape needs no bind: Ryoku's own control-menu route reaches this
# item's Controls drawer through its sidebar contribution.
step "Setting keybinds and floating Zen's picture-in-picture player (fix 28)"
userlua=$CONFIG/hypr/user.lua
[[ -f $userlua ]] || cp /usr/share/ryoku/config/hypr/user.lua "$userlua"
for b in zen-pip caelestia-ryoku; do
    sed -i "/^-- >>> $b >>>\$/,/^-- <<< $b <<<\$/d" "$userlua"
done
sed -i -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$userlua"   # no trailing blank lines
{
    echo; sed -n '/^-- >>> zen-pip >>>$/,/^-- <<< zen-pip <<<$/p' "$HERE/fixes/hypr/user-blocks.lua"
    echo; cat "$HERE/hypr/caelestia.lua"
} >> "$userlua"
hyprctl reload >/dev/null || warn "hyprctl reload failed; log out and back in to load the keybinds"
[[ -z $(hyprctl configerrors 2>/dev/null | grep -v '^$') ]] || warn "Hyprland reports config errors: hyprctl configerrors"

# --- 7. wireless display ----------------------------------------------------------
step "Wireless display (Miracast)"
"$HERE/cast/install.sh" || warn "wireless display setup failed; re-run cast/install.sh"

# --- 8. KAMAL wordmark and the Fastfetch emblem ----------------------------------
step "Installing the KAMAL wordmark (boot splash and shell reload)"
"$HERE/wordmark/install.sh" || warn "wordmark install failed; re-run wordmark/install.sh"

step "Setting your account picture as the Fastfetch emblem"
"$HERE/fastfetch/install.sh" || warn "fastfetch emblem failed; re-run fastfetch/install.sh"

# --- 9. fonts --------------------------------------------------------------------
# The Microsoft fonts themselves need a Windows ISO: fixes/fonts/install.sh.
step "Smoothing Microsoft fonts in Zen Browser (fix 25)"
"$HERE/fixes/fonts/install.sh" --rule-only || warn "font rule failed; re-run fixes/fonts/install.sh --rule-only"

step "Done: $ITEM $version"
cat <<'EOF'
  SUPER + G              notification sidebar
  SUPER + I              Nexus (Caelestia settings)
  SUPER + SHIFT + B      take a movement break now
  SUPER + SHIFT + K      show the screen on a TV (Miracast)
  SUPER + Escape         Ryoku Controls, as a drawer on the right border
Back to another shell: Ryoku Settings > Subshells, or ryoku-shell barstyle <id>.
Uninstall: ryostore remove subshells kcaelestia && ryostore sources remove kamal
EOF
