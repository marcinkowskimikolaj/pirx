#!/bin/bash
# Install the latest Pirx release, or replace the copy you have:
#
#   curl -fsSL https://raw.githubusercontent.com/marcinkowskimikolaj/pirx/main/install.sh | bash
#
# It downloads the release from GitHub, checks its checksum and its signature, puts Pirx.app into
# Applications (PIRX_DIR=~/Applications for another folder) and opens it. It never asks for a password.
# Pirx is not notarized by Apple, so the signature check below is what vouches for the download.
set -euo pipefail

fail() { echo "Pirx: $*" >&2; exit 1; }

# In a function, so that a download of this script cut in half runs nothing.
main() {
    local releases="https://github.com/marcinkowskimikolaj/pirx/releases/latest/download"
    # The key every release is signed with, the same as in Updater.swift.
    local signed='identifier "pl.simplify.pirx" and certificate leaf = H"86655caf9c4103abb75336fc083f84a184ada593"'
    local folder="${PIRX_DIR:-/Applications}" zip

    [[ "$(uname -s)" == Darwin ]] || fail "this is a Mac app."
    [[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" == 1 ]] || fail "it needs a Mac with Apple silicon."
    [[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 15 ]] || fail "it needs macOS 15 or newer."
    mkdir -p "$folder" 2>/dev/null || true
    [[ -w "$folder" ]] || fail "you cannot write to $folder. Set another folder: curl ... | PIRX_DIR=~/Applications bash"
    folder="$(cd "$folder" && pwd -P)"
    local target="$folder/Pirx.app" next="$folder/.Pirx-new.app" old="$folder/.Pirx-old.app"

    temp="$(mktemp -d)"
    trap 'rm -rf "$temp"' EXIT
    cd "$temp"
    echo "Downloading Pirx..."
    curl -fsSL --retry 2 -o SHA256SUMS "$releases/SHA256SUMS" || fail "could not reach GitHub. Try again later."
    zip="$(awk '$2 ~ /^Pirx-[0-9.]+\.zip$/ { print $2; exit }' SHA256SUMS)"
    [[ -n "$zip" ]] || fail "the release has no zip."
    curl -fL --retry 2 --progress-bar -o "$zip" "$releases/$zip" || fail "the download failed. Try again."

    grep -F "  $zip" SHA256SUMS | shasum -a 256 -c - >/dev/null 2>&1 || fail "the download is damaged. Nothing was installed."
    ditto -x -k "$zip" unpacked || fail "the archive cannot be unpacked. Nothing was installed."
    codesign --verify --strict --deep -R="$signed" unpacked/Pirx.app 2>/dev/null || fail "the signature is not the one of Pirx. Nothing was installed."
    # Some terminals mark what they download; the checks above have passed, so the mark can go.
    xattr -dr com.apple.quarantine unpacked/Pirx.app 2>/dev/null || true

    # A run cut off halfway left the only copy there.
    [[ -e "$target" || ! -e "$old" ]] || mv "$old" "$target"
    rm -rf "$next" "$old"
    ditto unpacked/Pirx.app "$next" || fail "could not copy to $folder. Nothing was changed."
    # Only the app itself: "Pirx --mcp" are the links of running Claude Code and Codex sessions.
    pkill -f "^$target/Contents/MacOS/Pirx\$" 2>/dev/null && sleep 1 || true
    if [[ -e "$target" ]]; then
        mv "$target" "$old" || { rm -rf "$next"; fail "could not replace the old Pirx. Drag it to the Trash and try again."; }
    fi
    if ! mv "$next" "$target"; then
        [[ ! -e "$old" ]] || mv "$old" "$target"
        fail "could not put Pirx into $folder."
    fi

    rm -rf "$old"
    echo "Installed: $target ($(defaults read "$target/Contents/Info" CFBundleShortVersionString))"
    open "$target"
}

main "$@"
