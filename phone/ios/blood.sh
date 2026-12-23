#!/bin/bash
# Xcode runs this before it compiles anything: it builds the Blood part of the app as a library.
set -euo pipefail
cd "$SRCROOT/../.."
# Xcode does not read the shell's settings, so look where blood installs itself as well.
export PATH="$PATH:$HOME/.blood/bin:$HOME/.local/blood:/opt/homebrew/bin"
command -v blood >/dev/null || { echo "error: blood is not installed; see README.md"; exit 1; }

target=ios-arm64
if [[ "$PLATFORM_NAME" == iphonesimulator ]]; then target=ios-sim-arm64; fi
mkdir -p "$DERIVED_FILE_DIR"

# The renderer's source is in the package that `blood pkg fetch` downloaded.
ui="$(blood pkg info ui | sed -n 's/^ *cached: //p')"
[[ -f "$ui/mac/metal_mac.m" ]] || { echo "error: run 'blood pkg fetch' in the repository first"; exit 1; }
ln -sfn "$PWD/$ui" "$DERIVED_FILE_DIR/ui"

# blood is a Mac program, and Xcode's settings for the phone would confuse the compiler it calls.
env -u SDKROOT -u IPHONEOS_DEPLOYMENT_TARGET blood build phone --release --emit staticlib --target "$target" \
  --emit-header "$DERIVED_FILE_DIR/BloodApp.h" -o "$DERIVED_FILE_DIR/libBloodApp.a"
