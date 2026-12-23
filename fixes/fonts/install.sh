#!/usr/bin/env bash
#
# install.sh -- Microsoft fonts (fix 24), then smooth Calibri in Zen (fix 25).
#
# Usage:
#   ./install.sh [windows.iso]   fonts from the ISO if missing, then the rule
#                                (default ISO: newest ~/Downloads/Win*.iso)
#   ./install.sh --rule-only     only the fontconfig rule (the main install.sh does this)
#   ./install.sh --uninstall     remove the rule; the fonts stay
#
# Safe to re-run. No sudo. Extracting needs 7z and about 8 GB free in ~/.cache
# for a few minutes. The fonts are licensed: never commit them to this repo.

set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FONTS="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/windows"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}"
RULE_NAME=20-no-embedded-bitmaps.conf
RULE="${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/$RULE_NAME"

say() { printf 'fonts-fix: %s\n' "$*"; }
die() { printf 'fonts-fix: %s\n' "$*" >&2; exit 1; }

install_fonts() {  # [iso]
  local iso="${1:-}" image tmp
  if [[ -e $FONTS/calibri.ttf ]]; then
    say "Microsoft fonts already in $FONTS"
    return
  fi
  if [[ -z $iso ]]; then
    iso="$(ls -t "$HOME"/Downloads/Win*.iso 2>/dev/null | head -n1 || true)"
  fi
  if [[ ! -f $iso ]]; then
    say "no Windows ISO found; skipped the Microsoft fonts (pass one: install.sh <windows.iso>)"
    return
  fi
  command -v 7z >/dev/null || die "7z not found: sudo pacman -S 7zip"

  mkdir -p "$CACHE"
  tmp="$(mktemp -d -p "$CACHE" winfonts.XXXX)"
  trap "rm -rf -- '$tmp'" EXIT
  say "extracting the Windows image from $iso"
  7z e -y -o"$tmp" "$iso" sources/install.wim sources/install.esd >/dev/null
  image="$(find "$tmp" -maxdepth 1 -name 'install.*' -print -quit)"
  [[ -n $image ]] || die "no sources/install.wim or install.esd in $iso"
  # Multi-edition images prefix paths with the edition's number.
  7z e -y -o"$tmp/fonts" "$image" \
    {1/,}Windows/Fonts/'*.'{ttf,ttc,otf} >/dev/null
  [[ -e $tmp/fonts/calibri.ttf ]] || die "no Calibri in $image"
  mkdir -p "$FONTS"
  cp -- "$tmp"/fonts/* "$FONTS/"
  say "installed $(find "$tmp/fonts" -type f | wc -l) fonts in $FONTS"
}

install_rule() {
  if cmp -s -- "$HERE/$RULE_NAME" "$RULE"; then
    say "font rule already current"
  else
    install -Dm644 -- "$HERE/$RULE_NAME" "$RULE"
    say "installed $RULE; restart Zen to load it"
  fi
}

case "${1:-}" in
  --rule-only) install_rule ;;
  --uninstall)
    rm -f -- "$RULE"
    say "removed $RULE; restart Zen. The fonts stay in $FONTS"
    ;;
  -h|--help) sed -n '3,13p' "$0" ;;
  -*) die "unknown option: $1" ;;
  *)
    [[ -z ${1:-} || -f $1 ]] || die "no such file: $1"
    install_fonts "${1:-}"
    install_rule
    fc-cache -f "$(dirname -- "$FONTS")"
    ;;
esac
