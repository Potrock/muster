#!/usr/bin/env bash
# Builds Muster.app on a Mac.
#
#   app/mac/package.sh              build it into build/Muster.app
#   app/mac/package.sh --install    and put it in /Applications
#
# MUSTER_SIGN_ID   signing identity; without one the app is signed for this Mac only
# MUSTER_VERSION   version shown in Finder (default 0.1.0)
set -euo pipefail

die() { printf 'package.sh: %s\n' "$*" >&2; exit 1; }

INSTALL=0
case "${1:-}" in
  "") ;;
  --install) INSTALL=1 ;;
  *) die "unknown option: $1" ;;
esac

[[ "$(uname -s)" == Darwin ]] || die "Muster.app can only be built on a Mac"
xcode-select -p >/dev/null 2>&1 || die "install the Xcode Command Line Tools first: xcode-select --install"
command -v blood >/dev/null || die "blood is not on PATH; see README.md"

HERE="$(cd "$(dirname "$0")" && pwd -P)"
ROOT="$(cd "$HERE/../.." && pwd -P)"
VERSION="${MUSTER_VERSION:-0.1.0}"
SIGN_ID="${MUSTER_SIGN_ID:--}"
export MACOSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:-15.0}"
[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]] || die "invalid version: $VERSION"

cd "$ROOT"
mkdir -p build
WORK="$(mktemp -d "$ROOT/build/.package.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
APP="$WORK/Muster.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

blood build --release app -o "$APP/Contents/MacOS/Muster"
cp "$HERE/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"


cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleDisplayName</key><string>Muster</string>
  <key>CFBundleExecutable</key><string>Muster</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>app.muster</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>Muster</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>LSMinimumSystemVersion</key><string>$MACOSX_DEPLOYMENT_TARGET</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key><true/>
  <key>NSLocalNetworkUsageDescription</key><string>Muster connects to your team's server, which may be on this network.</string>
</dict>
</plist>
PLIST
plutil -lint -s "$APP/Contents/Info.plist"

if [[ "$SIGN_ID" == - ]]; then
  codesign --force --sign - --identifier app.muster "$APP"
else
  codesign --force --options runtime --timestamp --sign "$SIGN_ID" --identifier app.muster "$APP"
fi
codesign --verify --deep --strict "$APP"

place() {
  local to="$1/Muster.app"
  if [[ -e "$to" ]]; then
    [[ "$(defaults read "$to/Contents/Info" CFBundleIdentifier 2>/dev/null)" == app.muster ]] || die "$to is a different app; move it first"
    rm -rf "$to"
  fi
  ditto "$APP" "$to"
  printf '%s\n' "$to"
}

place "$ROOT/build"
if [[ "$INSTALL" == 1 ]]; then place /Applications; fi
