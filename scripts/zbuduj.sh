#!/usr/bin/env bash
# Zbuduj aplikację do build/Pirx.app. Używają tego zainstaluj.sh i wydaj.sh.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
name="${NAZWA:-Pirx}"
id="pl.simplify.pirx"        # nie zmieniać: do niego macOS przypisuje zgody
app="$root/build/$name.app"
version="$(tr -d "[:space:]" < "$root/VERSION")"

# Same narzędzia wiersza poleceń nie wystarczą: makra SwiftUI są tylko w Xcode.
if [[ -z "${DEVELOPER_DIR:-}" && "$(xcode-select -p 2>/dev/null)" != *.app/* ]]; then
    xcode="$(mdfind 'kMDItemCFBundleIdentifier == "com.apple.dt.Xcode"' | sort -V | tail -1)"
    [[ -n "$xcode" ]] || { echo "Potrzebny jest Xcode. Zainstaluj go z App Store i uruchom raz." >&2; exit 1; }
    export DEVELOPER_DIR="$xcode/Contents/Developer"
fi
"$root/scripts/podpis_lokalny.sh"
(cd "$root/swift" && swift build -c release --product PirxBar)
out="$root/swift/.build/release"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$out/PirxBar" "$app/Contents/MacOS/$name"
# Silnik modelu Pirxa. Sam model pobiera się dopiero z okna aplikacji.
"$root/scripts/pobierz_silnik.sh"
mkdir -p "$app/Contents/Frameworks"
cp "$root/build/runtime/lib/liblitert-lm.dylib" "$root/build/runtime/lib/libLiteRtDispatch_AppleCoreAI.dylib" "$app/Contents/Frameworks/"
cp "$root/keymap.json" "$root/docs/dla-ai.md" "$app/Contents/Resources/"
cp -R "$root/assets/font" "$root/assets/ikony" "$root/assets/jezyki" "$app/Contents/Resources/"
swift "$root/scripts/ikona.swift" "$root/assets/ikona/${IKONA:-pirx}.png" "$app/Contents/Resources/ikona.iconset"
iconutil -c icns -o "$app/Contents/Resources/AppIcon.icns" "$app/Contents/Resources/ikona.iconset"
rm -rf "$app/Contents/Resources/ikona.iconset"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>$name</string>
<key>CFBundleDisplayName</key><string>$name</string>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleExecutable</key><string>$name</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$version</string>
<key>CFBundleVersion</key><string>$(date +%Y%m%d%H%M)</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleDevelopmentRegion</key><string>pl</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>LSUIElement</key><true/>
<key>CFBundleURLTypes</key><array><dict><key>CFBundleURLName</key><string>$id</string><key>CFBundleURLSchemes</key><array><string>pirx</string></array></dict></array>
<key>NSAppleEventsUsageDescription</key><string>$name wykonuje polecenia w tej aplikacji.</string>
<key>NSMicrophoneUsageDescription</key><string>$name zamienia Twoją mowę na polecenia. Nagranie nie opuszcza tego Maca.</string>
<key>NSDocumentsFolderUsageDescription</key><string>$name szuka tu plików po nazwie.</string>
<key>NSDesktopFolderUsageDescription</key><string>$name szuka tu plików po nazwie.</string>
<key>NSDownloadsFolderUsageDescription</key><string>$name szuka tu plików po nazwie i pilnuje pobierania.</string>
<key>NSScreenCaptureUsageDescription</key><string>$name ogląda obraz okna, gdy sam tekst nie wystarcza.</string>
</dict></plist>
P
codesign --force --sign "Asystent lokalny" "$app/Contents/Frameworks/"*.dylib
codesign --force --sign "Asystent lokalny" "$app"
codesign --verify --strict "$app"

# Nic z tego Maca nie może wyjść razem z aplikacją.
if strings -a "$app/Contents/MacOS/$name" | grep -E "/Users/|/Volumes/[A-Za-z]" | grep -vE '^/(Users|Volumes)/$'; then
    echo "w programie są ścieżki tego Maca" >&2; exit 1
fi
echo "zbudowane: $app ($version)"
