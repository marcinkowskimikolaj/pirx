#!/usr/bin/env bash
# Zbuduj Pirxa z kodu i zainstaluj w folderze Aplikacje.
#
#   scripts/zainstaluj.sh
#   NAZWA=Inna scripts/zainstaluj.sh    inna nazwa
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
name="${NAZWA:-Pirx}"
id="pl.simplify.pirx"
app="$root/build/$name.app"
target="/Applications/$name.app"
"$root/scripts/zbuduj.sh"

# Tylko sama aplikacja: „Pirx --mcp" to łącza trwających sesji Claude Code i Codexa, które inaczej straciłyby narzędzia.
pkill -f "/MacOS/$name\$" 2>/dev/null && sleep 1 || true
# Poprzednia nazwa tej samej aplikacji.
for old in /Applications/*.app; do
    [[ "$old" != "$target" && "$(defaults read "$old/Contents/Info" CFBundleIdentifier 2>/dev/null)" == "$id" ]] || continue
    pkill -x "$(basename "$old" .app)" 2>/dev/null || true
    rm -rf "$old"
done
rm -rf "$target"
ditto "$app" "$target"
echo "zainstalowane: $target"
