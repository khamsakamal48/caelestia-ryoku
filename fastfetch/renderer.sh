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

# Ryoku tints the readout for the desktop's light or dark mode, but kitty stays
# dark (fixes/kitty), so light-mode headings are near-black on black. Swap each
# of Ryoku's tints for a terminal palette colour; colours you pinned don't match.
use_terminal_palette() {
  local colors="${config%/*}/ryoku-colors.json" role code rgb script=""
  [[ $effective == "$cache" && -r $colors ]] || return 0
  while read -r role code; do
    rgb=$(sed -n "s/.*\"$role\": *\"\([0-9;]*\)\".*/\1/p" "$colors")
    [[ -n $rgb ]] && script+="s/38;2;$rgb\([^0-9;]\)/$code\1/g;"
  done <<<'keys 32
section 32
title 39
muted 90
rule 90
green 33
yellow 34
red 31'
  sed -i "$script" "$cache"
}

if [[ -n "${KITTY_WINDOW_ID:-}" || "${TERM:-}" == "xterm-kitty" || "${TERM:-}" == "xterm-ghostty" || "${TERM_PROGRAM:-}" == "ghostty" ]]; then
  use_terminal_palette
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
