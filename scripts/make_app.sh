#!/bin/bash
# Builds "dist/Ekimei Studio.app". Only what changed is rebuilt.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --disable-sandbox --product EkimeiStudio
bin="$(swift build -c release --disable-sandbox --show-bin-path)"
app="dist/Ekimei Studio.app"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/EkimeiStudio" "$app/Contents/MacOS/"
cp -R "$bin/EkimeiStudio_StationKit.bundle" "$app/Contents/Resources/"

icon=.build/AppIcon.icns
if [ ! -f "$icon" ] || [ scripts/make_icon.swift -nt "$icon" ]; then
  rm -rf .build/AppIcon.iconset
  swift scripts/make_icon.swift .build/AppIcon.iconset
  iconutil -c icns .build/AppIcon.iconset -o "$icon"
fi
cp "$icon" "$app/Contents/Resources/"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Ekimei Studio</string>
  <key>CFBundleDisplayName</key><string>Ekimei Studio</string>
  <key>CFBundleIdentifier</key><string>com.ekimeistudio.app</string>
  <key>CFBundleExecutable</key><string>EkimeiStudio</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.graphics-design</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --sign - "$app"
echo "Built $app"
