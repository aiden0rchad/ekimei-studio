#!/bin/bash
# Packs the app for a GitHub release: "dist/release/Ekimei-Studio-<version>-arm64.dmg" and its checksum.
set -euo pipefail
cd "$(dirname "$0")/.."

# Swift writes the build folder's path into the app, so build where it doesn't hold anyone's name.
export BUILD_FOLDER=/tmp/ekimei-studio-build
scripts/make_dmg.sh
version="$(sed -n 's|.*CFBundleShortVersionString</key><string>\(.*\)</string>.*|\1|p' scripts/make_app.sh)"
name="Ekimei-Studio-$version-arm64.dmg"
stage="$(mktemp -d)"
trap 'hdiutil detach -quiet "$stage" || true' EXIT
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$stage" "dist/Ekimei Studio.dmg"
if grep -rqa "$HOME" "$stage/Ekimei Studio.app"; then echo "The app contains the path of your home folder. Not releasing it." >&2; exit 1; fi
mkdir -p dist/release
cp "dist/Ekimei Studio.dmg" "dist/release/$name"
cd dist/release
shasum -a 256 "$name" > SHA256SUMS
echo "Built dist/release/$name"
