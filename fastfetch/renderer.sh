#!/usr/bin/env bash
# Fastfetch renderer for the animated KAMAL emblem, run by ryoku-fastfetch
# through the `// ryoku:renderer caelestia-ryoku/emblem` line in
# ~/.config/fastfetch/config.jsonc (install.sh puts both in place).
#
# Fastfetch's kitty-direct logo shows one frame, and Ryoku rewrites the logo
# type back to kitty-direct, so this passes --logo-type kitty-icat on the
# command line instead: kitten icat sends every frame and kitty plays them.
# It only does that while the static KAMAL portrait is the chosen emblem in
# Ryoku Hub > Fastfetch; with any other emblem, or outside kitty/ghostty, it
# draws exactly as ryoku-fastfetch would.
set -uo pipefail

config="${XDG_CONFIG_HOME:-$HOME/.config}/fastfetch/config.jsonc"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/ryoku/fastfetch-effective.jsonc"
anim="$HOME/.local/share/caelestia-ryoku/fastfetch/emblem-anim.png"
static="kamal.png"

effective="$config"
if ryoku-hub fastfetch effective "$cache" 2>/dev/null; then
  effective="$cache"
fi

if [[ -n "${KITTY_WINDOW_ID:-}" || "${TERM:-}" == "xterm-kitty" || "${TERM:-}" == "xterm-ghostty" || "${TERM_PROGRAM:-}" == "ghostty" ]]; then
  if [[ -f $anim ]] && command -v kitten >/dev/null 2>&1 \
     && grep -q "\"source\": \"[^\"]*/ryoemblems/$static\"" "$effective"; then
    exec fastfetch --config "$effective" --pipe false --logo-type kitty-icat --logo "$anim" "$@"
  fi
  exec fastfetch --config "$effective" --pipe false "$@"
elif command -v chafa >/dev/null 2>&1; then
  exec fastfetch --config "$effective" --logo-type chafa "$@"
else
  exec fastfetch --config "$effective" --logo-type none "$@"
fi
