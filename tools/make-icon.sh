#!/bin/bash
# Regenerates the app icon from tools/make-icon.swift:
#   GPXViewer/Assets.xcassets/AppIcon.appiconset  (used by Xcode / App Store builds)
#   Config/AppIcon.icns                            (used by build.sh)
set -euo pipefail
cd "$(dirname "$0")/.."
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

swiftc -O -o "$TMP/make-icon" tools/make-icon.swift
"$TMP/make-icon" "$TMP/icon_1024.png"

SET="$TMP/AppIcon.iconset"
CAT="GPXViewer/Assets.xcassets/AppIcon.appiconset"
mkdir -p "$SET" "$CAT"
images=""
for s in 16 32 128 256 512; do
  d=$((s * 2))
  sips -z $s $s "$TMP/icon_1024.png" --out "$SET/icon_${s}x${s}.png" >/dev/null
  sips -z $d $d "$TMP/icon_1024.png" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
  cp "$SET/icon_${s}x${s}.png" "$SET/icon_${s}x${s}@2x.png" "$CAT/"
  images+="    { \"filename\" : \"icon_${s}x${s}.png\", \"idiom\" : \"mac\", \"scale\" : \"1x\", \"size\" : \"${s}x${s}\" },
    { \"filename\" : \"icon_${s}x${s}@2x.png\", \"idiom\" : \"mac\", \"scale\" : \"2x\", \"size\" : \"${s}x${s}\" },
"
done
printf '{\n  "images" : [\n%s  ],\n  "info" : { "author" : "xcode", "version" : 1 }\n}\n' "${images%,
}
" > "$CAT/Contents.json"
printf '{ "info" : { "author" : "xcode", "version" : 1 } }\n' > GPXViewer/Assets.xcassets/Contents.json

iconutil -c icns "$SET" -o Config/AppIcon.icns
echo "wrote $CAT and Config/AppIcon.icns"
