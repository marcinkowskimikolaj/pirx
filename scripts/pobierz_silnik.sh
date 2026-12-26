#!/usr/bin/env bash
# Pobiera silnik modelu Pirxa (LiteRT-LM i dodatek Apple Core AI, Apache 2.0) do build/runtime/lib.
# Wersje i sumy są stałe: inny plik nie wejdzie do aplikacji.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
litert=0.21.0.dev20261217 coreai=2.6.0.dev20261218
lib="$root/build/runtime/lib"

sprawdz() {
    echo "2cf700abd2b3ccce104a8728689c2e2e9ca2bdcbc530707f3ae6f132ad56c5a8  $lib/liblitert-lm.dylib
cbc11f6b32e828cf7664760e52b01db5e51fd0e012e2a0dfea034b26bb388f91  $lib/libLiteRtDispatch_AppleCoreAI.dylib" | shasum -a 256 -c --status 2>/dev/null
}
if sprawdz; then echo "silnik już jest"; exit; fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
python3 -m pip download --no-deps --quiet -d "$tmp" "litert-lm-api-nightly==$litert" "ai-edge-litert-sdk-apple-coreai-nightly==$coreai"
mkdir -p "$lib"
unzip -o -q -j "$tmp"/litert_lm_api_nightly-*.whl 'litert_lm/liblitert-lm.dylib' -d "$lib"
tar -xzf "$tmp"/ai_edge_litert_sdk_apple_coreai_nightly-*.tar.gz -C "$tmp"
# Adres biblioteki jest zapisany w pakiecie.
url="$(sed -n "s/.*'url': '\([^']*\)'.*/\1/p" "$(find "$tmp" -name setup.py | head -1)" | head -1)"
curl -fsSL -o "$tmp/coreai.zip" "$url"
unzip -o -q -j "$tmp/coreai.zip" 'macos_arm64/libLiteRtDispatch_AppleCoreAI.dylib' -d "$lib"
sprawdz || { echo "suma pobranego silnika się nie zgadza" >&2; exit 1; }
echo "silnik pobrany"
