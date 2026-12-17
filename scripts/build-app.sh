#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
swift build -c release --product Framelet
bin="$(swift build -c release --show-bin-path)"
mkdir -p dist
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
app="$staging/Framelet.app"
mkdir -p "$app/Contents/MacOS"
cp Resources/Info.plist "$app/Contents/Info.plist"
install -m 755 "$bin/Framelet" "$app/Contents/MacOS/Framelet"
codesign --force --sign - "$app"
ditto "$app" dist/Framelet.app
codesign --verify --strict dist/Framelet.app
printf 'Built %s/dist/Framelet.app\n' "$PWD"
