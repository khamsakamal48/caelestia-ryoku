#!/usr/bin/env bash
#
# install.sh -- keep a lid-shut laptop running on AC (fixes 2 + 18), the logind
# drop-in that keeps the login screen awake on AC (fix 19), and the root lid
# guard that hibernates or powers off a lid-shut laptop on battery whose
# suspend failed (fix 22).
#
# Ryoku 2.x has fixes 2 + 18 built in: `ryoku-power lid set keepRunningOnAc
# true` (Ryoku Settings > Power > Lid). Unlike the 1.x wrapper it locks the
# session when the lid shuts; VNC and SSH keep working. This script turns it
# on and removes the 1.x wrapper, its systemd drop-in and its user.lua block.
#
# Usage:
#   ./install.sh              install or update
#   ./install.sh --no-guard   the same without the lid guard (Macs cannot hibernate)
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

strip_write_user_lua() {  # <with-block: 0|1>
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

# The 1.x wrapper (fixes 2 + 18 before Ryoku had keepRunningOnAc).
remove_wrapper() {
  local changed=0
  if [[ -e $WRAPPER || -e $DROPIN ]]; then
    rm -f -- "$WRAPPER" "$DROPIN"
    rmdir -- "$DROPIN_DIR" "$BIN_DIR" 2>/dev/null || true
    changed=1
  fi
  if [[ -f $USER_LUA ]] && grep -Fxq -- "$BEGIN" "$USER_LUA"; then
    write_user_lua 0
    changed=1
  fi
  if ((changed)); then
    reload
    say "removed the 1.x ryoku-clamshell wrapper, drop-in and user.lua block"
  fi
}

case "${1:-}" in
  ""|--no-guard)
    command -v ryoku-power >/dev/null || die "ryoku-power not found: Ryoku 2.x is required"
    remove_wrapper
    ryoku-power lid set keepRunningOnAc true >/dev/null
    say "lid: $(ryoku-power lid get)"
    install_logind
    if [[ ${1:-} == --no-guard ]]; then
      say "installed: keepRunningOnAc, $LOGIND_DROPIN"
    else
      install_guard
      say "installed: keepRunningOnAc, $LOGIND_DROPIN, $GUARD_UNIT"
    fi
    ;;
  --uninstall)
    remove_wrapper
    ryoku-power lid set keepRunningOnAc false >/dev/null || true
    uninstall_logind
    uninstall_guard
    say "removed; Ryoku's stock lid policy is back"
    ;;
  -h|--help) sed -n '2,18p' "$0" ;;
  *) die "unknown option: $1" ;;
esac
