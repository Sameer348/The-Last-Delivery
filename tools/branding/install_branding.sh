#!/bin/sh
# Copies the rendered branding into the iOS asset catalog.
# Icons are flattened to opaque PNGs (the App Store rejects an alpha
# channel in app icons); the launch logo keeps its transparency.
set -eu
SRC=build/branding
ICONS=ios/Runner/Assets.xcassets/AppIcon.appiconset
LAUNCH=ios/Runner/Assets.xcassets/LaunchImage.imageset
TMP=$(mktemp -d)

# Flatten: PNG -> max-quality JPEG (drops alpha) -> PNG.
sips -s format jpeg -s formatOptions 100 "$SRC/icon_1024.png" --out "$TMP/icon.jpg" >/dev/null
sips -s format png "$TMP/icon.jpg" --out "$TMP/icon.png" >/dev/null

for spec in 1024x1024@1x:1024 20x20@1x:20 20x20@2x:40 20x20@3x:60 \
  29x29@1x:29 29x29@2x:58 29x29@3x:87 40x40@1x:40 40x40@2x:80 \
  40x40@3x:120 60x60@2x:120 60x60@3x:180 76x76@1x:76 76x76@2x:152 \
  83.5x83.5@2x:167; do
  name=${spec%%:*}
  px=${spec##*:}
  sips -z "$px" "$px" "$TMP/icon.png" --out "$ICONS/Icon-App-$name.png" >/dev/null
done

cp "$SRC/launch_1x.png" "$LAUNCH/LaunchImage.png"
cp "$SRC/launch_2x.png" "$LAUNCH/LaunchImage@2x.png"
cp "$SRC/launch_3x.png" "$LAUNCH/LaunchImage@3x.png"
rm -rf "$TMP"
echo "Branding installed."
