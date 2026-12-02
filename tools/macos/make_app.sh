#!/usr/bin/env bash
# Wraps a built MarioKartSuperCircuitRecomp into a double-clickable macOS .app.
#   usage: tools/macos/make_app.sh [build-dir] [out-dir]   (defaults: build, release-macos)
# No ROM, BIOS, generated code or save data is packaged: the recomp-ui launcher asks
# for them on first run. Per-user files live in
#   ~/Library/Application Support/MarioKartSuperCircuitRecomp
# Optional: ICON=path/to/AppIcon.icns bundles an icon you supply.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILD="${1:-$ROOT/build}"; OUT="${2:-$ROOT/release-macos}"
[ -x "$BUILD/MarioKartSuperCircuitRecomp" ] || { echo "Build the game first: $BUILD" >&2; exit 1; }
VERSION="$(sed -n 's/^project(MarioKartSuperCircuitRecomp VERSION \([0-9.]*\).*/\1/p' "$ROOT/CMakeLists.txt")"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
APP_NAME=MarioKartSuperCircuitRecomp.app
APP="$OUT/$APP_NAME"
STAGING="$OUT/.mksc-app-staging"
STAGED_APP="$STAGING/$APP_NAME"
PREVIOUS="$STAGING/previous.app"
MACOS="$STAGED_APP/Contents/MacOS"
if ! mkdir "$STAGING"; then
    echo "Cannot create the bundle staging directory: $STAGING" >&2
    exit 1
fi

cleanup() {
    local status=$?
    if [[ -e "$PREVIOUS" || -L "$PREVIOUS" ]]; then
        if [[ ! -e "$APP" && ! -L "$APP" ]]; then
            if ! mv "$PREVIOUS" "$APP"; then
                echo "Could not restore the previous app. It is at $PREVIOUS." >&2
                return 1
            fi
        fi
    fi
    rm -rf "$STAGING"
    return "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

mkdir -p "$MACOS" "$STAGED_APP/Contents/Resources"
cp "$BUILD/MarioKartSuperCircuitRecomp" "$MACOS/MarioKartSuperCircuitRecomp-bin"
# Data files belong in Contents/Resources: codesign refuses to seal them in Contents/MacOS.
RES="$STAGED_APP/Contents/Resources"
cp -R "$BUILD/assets" "$RES/"
cp -R "$ROOT/mods/preloaded" "$RES/mods"
cp "$ROOT/game.toml" "$RES/"
cat > "$MACOS/MarioKartSuperCircuitRecomp" <<'EOS'
#!/bin/bash
# The runtime locates mods and settings next to argv[0].
set -e
D="$(cd "$(dirname "$0")" && pwd)"; R="$D/../Resources"
S="$HOME/Library/Application Support/MarioKartSuperCircuitRecomp"
mkdir -p "$S/saves"; cd "$S"
# macOS cp -n exits 1 when it skips existing files, which would abort every run after the first.
cp -Rn "$R/mods" "$R/assets" . || true
[ -f game.toml ] || cp "$R/game.toml" game.toml
ln -sfn "$D/MarioKartSuperCircuitRecomp-bin" .mksc-runtime
exec ./.mksc-runtime --bios-hle "$@"
EOS
chmod +x "$MACOS/MarioKartSuperCircuitRecomp"
ICONKEY=""
if [ -n "${ICON:-}" ]; then cp "$ICON" "$STAGED_APP/Contents/Resources/AppIcon.icns"; ICONKEY='<key>CFBundleIconFile</key><string>AppIcon</string>'; fi
cat > "$STAGED_APP/Contents/Info.plist" <<EOP
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Mario Kart Super Circuit Recomp</string>
<key>CFBundleExecutable</key><string>MarioKartSuperCircuitRecomp</string>
<key>CFBundleIdentifier</key><string>io.github.mstan.mksc-recomp</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>${VERSION}</string>
<key>NSHighResolutionCapable</key><true/>
${ICONKEY}
</dict></plist>
EOP
# Ad-hoc sign the executables so Apple Silicon will run the local build.
codesign --force -s - "$MACOS/MarioKartSuperCircuitRecomp-bin"
codesign --force -s - "$STAGED_APP"
codesign --verify --strict "$STAGED_APP"
if [[ -e "$APP" || -L "$APP" ]]; then
    mv "$APP" "$PREVIOUS"
fi
mv "$STAGED_APP" "$APP"
echo "Built $APP"
