#!/usr/bin/env bash
#
# install.sh -- install the AC-awake ryoku-clamshell wrapper (fixes 2 + 18)
# the logind drop-in that keeps the login screen awake on AC (fix 19), and the
# root lid guard that hibernates or powers off a lid-shut laptop on battery
# whose suspend failed (fix 22).
#
# Three places call ryoku-clamshell, and all three must get the wrapper:
#   1. the ryoku-clamshell.service daemon   -> systemd drop-in (ExecStart)
#   2. Hyprland's lid binds and `lid sync`  -> PATH set in ~/.config/hypr/user.lua
#   3. anything else on PATH                -> same PATH entry
# The wrapper lives in ~/.local/lib/ryoku-fixes/bin, NOT ~/.local/bin: `ryoku
# doctor` deletes ~/.local/bin files that shadow packaged commands.
#
# The user.lua block also checks on every Hyprland start/reload that the
# wrapper and drop-in still exist, and raises a critical notification if an
# update removed them.
#
# Usage:
#   ./install.sh              install or update, then restart the daemon
#   ./install.sh --uninstall  remove everything this script installed
#
# Safe to re-run. user.lua is backed up before each change.

set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/lib/ryoku-fixes/bin"
WRAPPER="$BIN_DIR/ryoku-clamshell"
DROPIN_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/ryoku-clamshell.service.d"
DROPIN="$DROPIN_DIR/ac-awake.conf"
USER_LUA="${XDG_CONFIG_HOME:-$HOME/.config}/hypr/user.lua"
LOGIND_DROPIN=/etc/systemd/logind.conf.d/20-ryoku-fixes-lid-ac.conf
BEGIN='-- >>> clamshell-ac-awake >>>'
END='-- <<< clamshell-ac-awake <<<'

say() { printf 'clamshell-fix: %s\n' "$*"; }
die() { printf 'clamshell-fix: %s\n' "$*" >&2; exit 1; }

strip_block() {
  awk -v b="$BEGIN" -v e="$END" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    !skip
  ' "$USER_LUA"
}

block() {
  cat <<EOF
$BEGIN
-- AC-awake clamshell (caelestia-ryoku fixes/clamshell, fixes 2 + 18). Put the
-- wrapper ahead of /usr/bin so Hyprland's lid binds and \`lid sync\` use its
-- policy, and warn loudly if a Ryoku update deleted the wrapper or drop-in.
-- Installed by fixes/clamshell/install.sh; --uninstall removes this block.
do
    local home = os.getenv("HOME") or ""
    local dir = home .. "/.local/lib/ryoku-fixes/bin"
    local path = os.getenv("PATH") or "/usr/bin"
    if not (":" .. path .. ":"):find(":" .. dir .. ":", 1, true) then
        hl.env("PATH", dir .. ":" .. path)
    end
    local function missing(p)
        local f = io.open(p, "r")
        if f then f:close(); return false end
        return true
    end
    if missing(dir .. "/ryoku-clamshell")
        or missing(home .. "/.config/systemd/user/ryoku-clamshell.service.d/ac-awake.conf") then
        hl.exec_cmd("notify-send -u critical 'Clamshell fix missing' "
            .. "'A docked, lid-shut laptop may suspend. Re-run caelestia-ryoku/fixes/clamshell/install.sh'")
    end
end
$END
EOF
}

write_user_lua() {  # <with-block: 0|1>
  local tmp
  [[ -d ${USER_LUA%/*} ]] || die "${USER_LUA%/*} not found"
  tmp="$(mktemp "${USER_LUA}.XXXXXX")"
  if [[ -f $USER_LUA ]]; then
    cp -p -- "$USER_LUA" "$USER_LUA.bak-$(date +%Y%m%d-%H%M%S)"
    strip_block >"$tmp"
    chmod --reference="$USER_LUA" "$tmp"
  fi
  if [[ $1 == 1 ]]; then
    { printf '\n'; block; } >>"$tmp"
  fi
  cat -s -- "$tmp" >"$tmp.s" && mv -- "$tmp.s" "$tmp"
  mv -- "$tmp" "$USER_LUA"
}

# Fix 19: logind's own policy for the login screen, logout and boot. Needs root;
# skipped when the installed copy is already current. HUP makes logind re-read
# its config without ending sessions.
install_logind() {
  if cmp -s -- "$HERE/logind-ac-awake.conf" "$LOGIND_DROPIN"; then
    say "logind drop-in already current"
    return
  fi
  sudo install -Dm644 -- "$HERE/logind-ac-awake.conf" "$LOGIND_DROPIN"
  sudo systemctl kill -s HUP systemd-logind
  say "installed $LOGIND_DROPIN; logind reloaded"
}

uninstall_logind() {
  [[ -e $LOGIND_DROPIN ]] || return 0
  sudo rm -f -- "$LOGIND_DROPIN"
  sudo systemctl kill -s HUP systemd-logind
  say "removed $LOGIND_DROPIN; logind reloaded"
}

# Fix 22: root lid guard. A suspend that the kernel refuses with the lid shut on
# battery is retried, then hibernated, then powered off. Needs root.
GUARD_BIN=/usr/local/lib/ryoku-fixes/ryoku-lid-guard
GUARD_UNIT=/etc/systemd/system/ryoku-lid-guard@.service
install_guard() {
  if cmp -s -- "$HERE/ryoku-lid-guard" "$GUARD_BIN" &&
    cmp -s -- "$HERE/ryoku-lid-guard@.service" "$GUARD_UNIT"; then
    sudo systemctl enable --now "ryoku-lid-guard@$USER.service" >/dev/null
    say "lid guard already current"
    return
  fi
  sudo install -Dm755 -- "$HERE/ryoku-lid-guard" "$GUARD_BIN"
  sudo install -Dm644 -- "$HERE/ryoku-lid-guard@.service" "$GUARD_UNIT"
  sudo systemctl daemon-reload
  sudo systemctl enable "ryoku-lid-guard@$USER.service" >/dev/null
  sudo systemctl restart "ryoku-lid-guard@$USER.service"
  say "installed lid guard (ryoku-lid-guard@$USER.service)"
}

uninstall_guard() {
  [[ -e $GUARD_UNIT || -e $GUARD_BIN ]] || return 0
  sudo systemctl disable --now "ryoku-lid-guard@$USER.service" >/dev/null 2>&1 || true
  sudo rm -f -- "$GUARD_UNIT" "$GUARD_BIN"
  sudo rmdir -- "${GUARD_BIN%/*}" 2>/dev/null || true
  sudo systemctl daemon-reload
  say "removed lid guard"
}

reload() {
  systemctl --user daemon-reload
  systemctl --user restart ryoku-clamshell.service
  if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    hyprctl reload >/dev/null
    say "Hyprland reloaded"
  fi
}

case "${1:-}" in
  "")
    grep -qE '^clamshell_wanted\(\)' /usr/bin/ryoku-clamshell \
      && grep -qE '^disable_internal_panels\(\)' /usr/bin/ryoku-clamshell \
      && grep -qF 'if [[ ${BASH_SOURCE[0]} == "$0" ]]; then' /usr/bin/ryoku-clamshell \
      || die "/usr/bin/ryoku-clamshell changed shape; port the wrapper by hand (see README fix 18)"
    install -Dm755 "$HERE/ryoku-clamshell" "$WRAPPER"
    install -Dm644 "$HERE/ac-awake.conf" "$DROPIN"
    # The first install lived in ~/.local/bin; ryoku doctor deletes it there.
    rm -f -- "$HOME/.local/bin/ryoku-clamshell"
    write_user_lua 1
    reload
    install_logind
    install_guard
    say "installed: $WRAPPER, $DROPIN, user.lua block, $LOGIND_DROPIN, $GUARD_UNIT"
    ;;
  --uninstall)
    rm -f -- "$WRAPPER" "$DROPIN"
    rmdir -- "$DROPIN_DIR" "$BIN_DIR" 2>/dev/null || true
    [[ -f $USER_LUA ]] && grep -Fxq -- "$BEGIN" "$USER_LUA" && write_user_lua 0
    reload
    uninstall_logind
    uninstall_guard
    say "removed; stock ryoku-clamshell policy is back"
    ;;
  -h|--help) sed -n '2,22p' "$0" ;;
  *) die "unknown option: $1" ;;
esac
