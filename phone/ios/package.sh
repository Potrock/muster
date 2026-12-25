#!/usr/bin/env bash
# Builds Muster for the iPhone.
#
#   phone/ios/package.sh                build it for the simulator, into build/ios
#   phone/ios/package.sh --simulator    and open it in the simulator that is running
#   phone/ios/package.sh --install      build it for a real iPhone and put it on the one that is connected
#
# MUSTER_TEAM        your Apple team ID, needed for a real iPhone. Xcode has to be signed in to that account
# MUSTER_BUNDLE_ID   the app's identifier (default app.muster.phone). Apple lets one team use each
# MUSTER_PUSH        1 for notifications from the server, which needs a paid Apple account
# MUSTER_VERSION     version shown in Settings (default 0.1.0)
set -euo pipefail

die() { printf 'package.sh: %s\n' "$*" >&2; exit 1; }

MODE="${1:-}"
case "$MODE" in ""|--simulator|--install) ;; *) die "unknown option: $MODE" ;; esac

[[ "$(uname -s)" == Darwin ]] || die "the iPhone app can only be built on a Mac"
xcrun --sdk iphoneos --show-sdk-path >/dev/null 2>&1 || die "install Xcode with its iOS platform first"
command -v blood >/dev/null || die "blood is not on PATH; see README.md"

HERE="$(cd "$(dirname "$0")" && pwd -P)"
ROOT="$(cd "$HERE/../.." && pwd -P)"
ID="${MUSTER_BUNDLE_ID:-app.muster.phone}"
VERSION="${MUSTER_VERSION:-0.1.0}"
[[ "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]] || die "invalid version: $VERSION"
[[ "$ID" =~ ^[A-Za-z0-9.-]+$ ]] || die "invalid identifier: $ID"

SET=(SYMROOT="$ROOT/build/ios" OBJROOT="$ROOT/build/ios/work" PRODUCT_BUNDLE_IDENTIFIER="$ID" MARKETING_VERSION="$VERSION")
build() { xcodebuild -quiet -project "$HERE/Muster.xcodeproj" -configuration Release "$@" "${SET[@]}" build; }

if [[ "$MODE" != --install ]]; then
  build -target Muster -sdk iphonesimulator -arch arm64
  APP="$ROOT/build/ios/Release-iphonesimulator/Muster.app"
  printf '%s\n' "$APP"
  if [[ "$MODE" == --simulator ]]; then
    xcrun simctl install booted "$APP" || die "start a simulator first: open -a Simulator"
    xcrun simctl launch booted "$ID"
  fi
  exit 0
fi

[[ -n "${MUSTER_TEAM:-}" ]] || die "set MUSTER_TEAM to your Apple team ID, or open phone/ios/Muster.xcodeproj and press Run"
LIST="$(mktemp)"
trap 'rm -f "$LIST"' EXIT
xcrun devicectl list devices --json-output "$LIST" >/dev/null
# A phone that was just plugged in does not say yet that it is a physical one.
read -r PHONE UDID < <(python3 -I - "$LIST" <<'PY'
import json, sys
for d in json.load(open(sys.argv[1]))["result"]["devices"]:
    if d["hardwareProperties"].get("deviceType") == "iPhone" and d["hardwareProperties"].get("reality") != "simulated" and d["connectionProperties"].get("pairingState") == "paired":
        print(d["identifier"], d["hardwareProperties"]["udid"]); break
PY
) || true
[[ -n "${UDID:-}" ]] || die "no iPhone found; connect it, unlock it and trust this Mac"
SET+=(DEVELOPMENT_TEAM="$MUSTER_TEAM")
if [[ "${MUSTER_PUSH:-0}" == 1 ]]; then SET+=(CODE_SIGN_ENTITLEMENTS=Muster/Push.entitlements); fi
# Apple only lets the app onto phones the team has registered, so this registers the one that is connected.
build -scheme Muster -destination "id=$UDID" -allowProvisioningUpdates -allowProvisioningDeviceRegistration
APP="$ROOT/build/ios/Release-iphoneos/Muster.app"
xcrun devicectl device install app --device "$PHONE" "$APP"
printf '%s\n' "$APP"
