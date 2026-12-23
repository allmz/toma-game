#!/bin/bash
set -euo pipefail

launch_path="$1"
desktop_path="$2"
shortcut="$desktop_path/Играть в Тому.command"
signature='# Toma generated desktop launcher'

test -x "$launch_path"
mkdir -p "$desktop_path"
if [[ -e "$shortcut" || -L "$shortcut" ]]; then
    if [[ -L "$shortcut" ]] || ! grep -Fqx "$signature" "$shortcut"; then
        exit 0
    fi
fi

temporary="$(mktemp "$desktop_path/.toma-launcher.XXXXXXXX")"
{
    printf '%s\n' '#!/bin/bash' "$signature"
    printf 'exec %q "$@"\n' "$launch_path"
} >"$temporary"
chmod +x "$temporary"
mv -f "$temporary" "$shortcut"
printf 'Ярлык игры: %s\n' "$shortcut"
