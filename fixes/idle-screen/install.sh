#!/usr/bin/env bash
#
# install.sh -- keep idle-off screens off until there is real input (fix 26).
#
# Installs the patched ryoku-idle, a drop-in for ryoku-idle.service and a hook
# in ~/.config/hypr/user.lua, then restarts the idle service. No sudo.
#
# Usage:
#   ./install.sh              install or update
#   ./install.sh --uninstall  remove all three
#
# Safe to re-run.

set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/lib/ryoku-fixes/idle/ryoku-idle"
DROPIN="$HOME/.config/systemd/user/ryoku-idle.service.d/caelestia-idle-screen.conf"
USER_LUA="$HOME/.config/hypr/user.lua"

say() { printf 'idle-screen-fix: %s\n' "$*"; }

strip_block() {
  sed '/^-- >>> idle-screen >>>$/,/^-- <<< idle-screen <<<$/d' "$USER_LUA"
}

write_user_lua() {  # new content on stdin
  local tmp
  tmp="$(mktemp)"
  cat >"$tmp"
  if cmp -s "$tmp" "$USER_LUA"; then
    say "user.lua already current"
  else
    luac -p "$tmp"
    cp -p "$USER_LUA" "$USER_LUA.bak-$(date +%Y%m%d-%H%M%S)"
    cat "$tmp" >"$USER_LUA"
    say "updated $USER_LUA (backup beside it)"
  fi
  rm -f "$tmp"
}

restart_idle() {
  systemctl --user daemon-reload
  systemctl --user restart ryoku-idle.service
  say "ryoku-idle.service: $(systemctl --user is-active ryoku-idle.service)"
}

case "${1:-}" in
  "")
    if grep -q output-sync /usr/bin/ryoku-idle; then
      say "the packaged ryoku-idle already has this fix; run --uninstall instead"
      exit 0
    fi
    install -Dm755 "$HERE/ryoku-idle" "$BIN"
    install -Dm644 "$HERE/ryoku-idle.service.conf" "$DROPIN"
    { strip_block; cat "$HERE/user-block.lua"; } | write_user_lua
    restart_idle
    ;;
  --uninstall)
    rm -f "$BIN" "$DROPIN"
    strip_block | write_user_lua
    restart_idle
    ;;
  -h|--help) sed -n '2,13p' "$0" ;;
  *) say "unknown option: $1" >&2; exit 1 ;;
esac
