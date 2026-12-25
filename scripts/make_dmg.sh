#!/bin/bash
# Builds the app, then packs it into "dist/Ekimei Studio.dmg" beside a shortcut to Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/make_app.sh
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
# Moved, not copied: a second app in dist would show up beside the installed one in Launchpad.
mv "dist/Ekimei Studio.app" "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname "Ekimei Studio" -srcfolder "$stage" -format UDZO "dist/Ekimei Studio.dmg"
echo "Built dist/Ekimei Studio.dmg"
