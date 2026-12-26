#!/usr/bin/env bash
# Własny podpis na tym Macu: dzięki niemu zgody macOS zostają po przebudowie
# aplikacji. Certyfikat nie dostaje żadnego zaufania w systemie.
set -euo pipefail
name="Asystent lokalny"
security find-certificate -c "$name" >/dev/null 2>&1 && { echo "podpis już jest"; exit 0; }
umask 077
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
pass="$(/usr/bin/openssl rand -hex 24)"
/usr/bin/openssl req -x509 -newkey rsa:3072 -nodes -days 3650 -subj "/CN=$name" \
	-addext "basicConstraints=critical,CA:FALSE" -addext "keyUsage=critical,digitalSignature" \
	-addext "extendedKeyUsage=critical,codeSigning" -keyout "$dir/k" -out "$dir/c" 2>/dev/null
/usr/bin/openssl pkcs12 -export -in "$dir/c" -inkey "$dir/k" -out "$dir/p" -passout "pass:$pass" -name "$name"
security import "$dir/p" -k "$HOME/Library/Keychains/login.keychain-db" -f pkcs12 -P "$pass" -T /usr/bin/codesign
