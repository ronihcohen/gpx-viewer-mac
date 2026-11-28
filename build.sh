#!/bin/bash
# Builds "build/GPX Viewer.app" with swiftc. Works with Xcode or with just the
# Command Line Tools. Set ARCHS="arm64" for a faster, Apple-silicon-only build.
#
#   ./build.sh            build only
#   ./build.sh --install  build, copy to /Applications, and make it the
#                         default app for .gpx files on this Mac
set -euo pipefail
cd "$(dirname "$0")"

INSTALL=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    -h|--help) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $arg (try --help)" >&2; exit 64 ;;
  esac
done

APP_NAME="GPX Viewer"
EXEC="GPXViewer"
BUNDLE_ID="com.example.GPXViewer"
VERSION="1.0"
MIN_MACOS="14.0"
ARCHS=${ARCHS:-"arm64 x86_64"}
OUT="build"
APP="$OUT/$APP_NAME.app"

SOURCES=()
while IFS= read -r -d '' f; do SOURCES+=("$f"); done < <(find GPXViewer -name '*.swift' -print0)

# Newest SDK first. Some Command Line Tools SDKs lack the SwiftUI macro
# plugins, so fall back to an older SDK if the build fails.
candidate_sdks() {
  if [[ -n "${SDK:-}" ]]; then echo "$SDK"; return; fi
  xcrun --sdk macosx --show-sdk-path 2>/dev/null || true
  ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX[0-9]*.sdk 2>/dev/null | sort -V -r || true
}

mkdir -p "$OUT"
built_sdk=""
while IFS= read -r sdk; do
  [[ -z "$sdk" || ! -d "$sdk" ]] && continue
  echo "Compiling with $(basename "$sdk") for: $ARCHS"
  ok=1
  for arch in $ARCHS; do
    if ! xcrun swiftc -swift-version 5 -O -wmo -module-name "$EXEC" \
         -sdk "$sdk" -target "$arch-apple-macos$MIN_MACOS" \
         -o "$OUT/$EXEC-$arch" "${SOURCES[@]}" 2> "$OUT/build-$arch.log"; then
      ok=0; break
    fi
  done
  if [[ $ok == 1 ]]; then built_sdk=$sdk; break; fi
  echo "  …failed with this SDK, trying the next one"
done < <(candidate_sdks)

if [[ -z "$built_sdk" ]]; then
  echo "Build failed:"; cat "$OUT"/build-*.log; exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
BINARIES=()
for arch in $ARCHS; do BINARIES+=("$OUT/$EXEC-$arch"); done
lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/$EXEC"
rm -f "${BINARIES[@]}"
cp GPXViewer/Resources/* Config/AppIcon.icns "$APP/Contents/Resources/"

PLIST="$APP/Contents/Info.plist"
cp Config/Info.plist "$PLIST"
pb() { /usr/libexec/PlistBuddy -c "$1" "$PLIST"; }
pb "Add :CFBundleExecutable string $EXEC"
pb "Add :CFBundleIdentifier string $BUNDLE_ID"
pb "Add :CFBundleName string \"$APP_NAME\""
pb "Add :CFBundleDisplayName string \"$APP_NAME\""
pb "Add :CFBundlePackageType string APPL"
pb "Add :CFBundleShortVersionString string $VERSION"
pb "Add :CFBundleVersion string 1"
pb "Add :CFBundleInfoDictionaryVersion string 6.0"
pb "Add :CFBundleDevelopmentRegion string en"
pb "Add :LSMinimumSystemVersion string $MIN_MACOS"
pb "Add :LSApplicationCategoryType string public.app-category.navigation"
pb "Add :NSHighResolutionCapable bool true"
pb "Add :CFBundleIconFile string AppIcon"

codesign --force --sign - "$APP" >/dev/null 2>&1
echo "Built $APP"

if [[ $INSTALL == 1 ]]; then
  DEST="/Applications/$APP_NAME.app"
  if [[ -d "$DEST" ]]; then
    existing_id=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$DEST/Contents/Info.plist" 2>/dev/null || true)
    if [[ "$existing_id" != "$BUNDLE_ID" ]]; then
      echo "$DEST belongs to a different app ($existing_id); not replacing it." >&2
      exit 1
    fi
    rm -rf "$DEST"
  fi
  ditto "$APP" "$DEST"

  # Register the installed copy, and forget the one in build/ so .gpx files
  # always open the copy in /Applications.
  LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  "$LSREGISTER" -u "$PWD/$APP" 2>/dev/null || true
  "$LSREGISTER" -f "$DEST"
  echo "Installed $DEST"

  echo "Default app for .gpx files:"
  HELPER="$OUT/set-default-app"
  if ! xcrun swiftc -sdk "$built_sdk" -o "$HELPER" tools/set-default-app.swift 2> "$OUT/helper.log"; then
    cat "$OUT/helper.log"; exit 1
  fi
  "$HELPER" "$DEST"

  if pgrep -x "$EXEC" >/dev/null; then
    echo "GPX Viewer is running: quit and reopen it to use the new build."
  fi
fi
