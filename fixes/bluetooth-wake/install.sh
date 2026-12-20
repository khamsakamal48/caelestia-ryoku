#!/usr/bin/env bash
#
# install.sh -- let Bluetooth input devices wake the laptop from suspend (fix 23).
#
# Installs a udev rule that turns USB wakeup on for the Bluetooth adapter,
# applies it to the running system, and makes sure every paired keyboard and
# mouse is marked WakeAllowed in BlueZ.
#
# Usage:
#   ./install.sh              install or update
#   ./install.sh --uninstall  remove the rule and turn wakeup back off
#
# Safe to re-run. Needs sudo for the udev rule and the sysfs write.

set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
RULE_NAME=90-ryoku-fixes-bt-wake.rules
RULE=/etc/udev/rules.d/$RULE_NAME

say() { printf 'bt-wake-fix: %s\n' "$*"; }
die() { printf 'bt-wake-fix: %s\n' "$*" >&2; exit 1; }

# The USB device behind hci0 (the interface's parent), e.g. .../usb3/3-10.
adapter_dev() {
  local d
  d="$(readlink -f /sys/class/bluetooth/hci0/device 2>/dev/null)" || return 1
  [[ -n $d ]] || return 1
  d="${d%/*}"
  [[ -e $d/power/wakeup ]] || return 1
  printf '%s\n' "$d"
}

set_live() {  # <enabled|disabled>
  local d
  if ! d="$(adapter_dev)"; then
    say "no Bluetooth adapter with a wakeup switch found; skipped the live setting"
    return
  fi
  printf '%s\n' "$1" | sudo tee "$d/power/wakeup" >/dev/null
  say "$d/power/wakeup: $(<"$d/power/wakeup")"
}

# Paired keyboards and mice must also be allowed to wake (BlueZ WakeAllowed).
allow_inputs() {
  command -v bluetoothctl >/dev/null || return 0
  local mac info
  while read -r _ mac _; do
    info="$(bluetoothctl info "$mac" 2>/dev/null)" || continue
    grep -Eq 'Icon: input-(keyboard|mouse|tablet|gaming)' <<<"$info" || continue
    if grep -q 'WakeAllowed: no' <<<"$info"; then
      bluetoothctl wake "$mac" on >/dev/null 2>&1 &&
        say "WakeAllowed on for $(sed -n 's/^\s*Name: //p' <<<"$info")"
    fi
  done < <(bluetoothctl devices Paired 2>/dev/null)
}

case "${1:-}" in
  "")
    if cmp -s -- "$HERE/$RULE_NAME" "$RULE"; then
      say "udev rule already current"
    else
      sudo install -Dm644 -- "$HERE/$RULE_NAME" "$RULE"
      sudo udevadm control --reload
      say "installed $RULE"
    fi
    set_live enabled
    allow_inputs
    ;;
  --uninstall)
    if [[ -e $RULE ]]; then
      sudo rm -f -- "$RULE"
      sudo udevadm control --reload
      say "removed $RULE"
    fi
    set_live disabled
    ;;
  -h|--help) sed -n '2,13p' "$0" ;;
  *) die "unknown option: $1" ;;
esac
