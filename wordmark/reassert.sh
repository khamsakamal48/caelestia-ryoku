#!/usr/bin/env bash
# Pacman hook action (zz-kamal-plymouth.hook): ryoku-desktop's upgrade scriptlet
# runs ryoku-boot-apply, which sets the Plymouth theme back to `ryoku`. Rebuild
# ryoku-kamal from Ryoku's current theme (so its script updates carry over),
# keep the KAMAL logo, make it the default again and rebuild the boot image.
# Installed by wordmark/install.sh to /usr/local/lib/kamal/plymouth-reassert.
set -uo pipefail
THEMES=/usr/share/plymouth/themes
BASE=ryoku
THEME=ryoku-kamal
[[ -d $THEMES/$BASE && -f $THEMES/$THEME/logo.png ]] || exit 0

stage=$(mktemp -d) || exit 0
trap 'rm -rf "$stage"' EXIT
cp -r "$THEMES/$BASE" "$stage/$THEME"
cp "$THEMES/$THEME/logo.png" "$stage/$THEME/logo.png"
mv "$stage/$THEME/$BASE.plymouth" "$stage/$THEME/$THEME.plymouth"
mv "$stage/$THEME/$BASE.script" "$stage/$THEME/$THEME.script"
sed -i -e "s/^Name=.*/Name=Ryoku Kamal/" \
       -e "s#$THEMES/$BASE/$BASE.script#$THEMES/$THEME/$THEME.script#" \
       -e "s#^ImageDir=$THEMES/$BASE\$#ImageDir=$THEMES/$THEME#" \
       "$stage/$THEME/$THEME.plymouth"

current=$(sed -n 's/^Theme=//p' /etc/plymouth/plymouthd.conf 2>/dev/null | tail -1)
if diff -rq "$stage/$THEME" "$THEMES/$THEME" >/dev/null 2>&1 && [[ $current == "$THEME" ]]; then
    exit 0
fi
rm -rf "${THEMES:?}/$THEME"
cp -r "$stage/$THEME" "$THEMES/$THEME"
chmod -R u=rwX,go=rX "$THEMES/$THEME"
plymouth-set-default-theme "$THEME"
if command -v limine-mkinitcpio >/dev/null; then
    limine-mkinitcpio
else
    mkinitcpio -P
fi
echo "KAMAL boot splash restored"
