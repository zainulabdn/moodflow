#!/bin/sh
# Resizes build/app_icon/*.png (made by tool/app_icon_test.dart) into the iOS
# and Android icon folders. Run from the project root:
#
#   flutter test tool/app_icon_test.dart && sh tool/install_app_icon.sh
set -e

src=build/app_icon/icon.png
fg=build/app_icon/foreground.png
ios=ios/Runner/Assets.xcassets/AppIcon.appiconset
res=android/app/src/main/res

resize() { sips -s format png -z "$2" "$2" "$1" --out "$3" >/dev/null; }

# iOS icons must not have an alpha channel.
opaque=build/app_icon/icon_opaque.png
swift tool/flatten_png.swift "$src" "$opaque"

# iOS: file name -> pixels.
for entry in \
  "Icon-App-20x20@1x 20" "Icon-App-20x20@2x 40" "Icon-App-20x20@3x 60" \
  "Icon-App-29x29@1x 29" "Icon-App-29x29@2x 58" "Icon-App-29x29@3x 87" \
  "Icon-App-40x40@1x 40" "Icon-App-40x40@2x 80" "Icon-App-40x40@3x 120" \
  "Icon-App-60x60@2x 120" "Icon-App-60x60@3x 180" \
  "Icon-App-76x76@1x 76" "Icon-App-76x76@2x 152" \
  "Icon-App-83.5x83.5@2x 167" "Icon-App-1024x1024@1x 1024"; do
  set -- $entry
  resize "$opaque" "$2" "$ios/$1.png"
done

# Android: density -> legacy icon pixels, adaptive foreground pixels.
for entry in "mdpi 48 108" "hdpi 72 162" "xhdpi 96 216" "xxhdpi 144 324" "xxxhdpi 192 432"; do
  set -- $entry
  resize "$src" "$2" "$res/mipmap-$1/ic_launcher.png"
  resize "$fg" "$3" "$res/mipmap-$1/ic_launcher_foreground.png"
done

echo "App icon installed."
