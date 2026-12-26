#!/usr/bin/env bash
# Przygotuj wydanie: build/wydanie/Pirx-<wersja>.dmg dla ludzi i .zip dla aktualizacji.
# Niczego nie publikuje. Wersję bierze z pliku VERSION.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(tr -d "[:space:]" < "$root/VERSION")"
out="$root/build/wydanie"
"$root/scripts/zbuduj.sh"
app="$root/build/Pirx.app"

rm -rf "$out"; mkdir -p "$out/dmg"
ditto -c -k --keepParent "$app" "$out/Pirx-$version.zip"
ditto "$app" "$out/dmg/Pirx.app"
ln -s /Applications "$out/dmg/Aplikacje"
cp "$root/assets/dmg/Najpierw przeczytaj.txt" "$out/dmg/"
hdiutil create -quiet -volname "Pirx $version" -srcfolder "$out/dmg" -fs HFS+ -format UDZO "$out/Pirx-$version.dmg"
rm -rf "$out/dmg"
(cd "$out" && shasum -a 256 Pirx-* > SHA256SUMS)
cat "$out/SHA256SUMS"
