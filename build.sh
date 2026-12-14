#!/bin/bash
# Build and package LidKeeper.app
#   ./build.sh             build; sign with Developer ID if available, else ad-hoc
#   ./build.sh --install   also copy it to /Applications
#   ./build.sh --release   Developer ID sign, notarize, staple, and zip to LidKeeper-<version>.zip
#
# Release prerequisites (one time):
#   - A "Developer ID Application" certificate in the login keychain
#   - Notary credentials: xcrun notarytool store-credentials lidkeeper-notary \
#       --apple-id <apple id> --team-id <team id>   (asks for an app-specific password)
# Override with SIGN_ID=<identity> or NOTARY_PROFILE=<profile>.
set -e
cd "$(dirname "$0")"

NOTARY_PROFILE="${NOTARY_PROFILE:-lidkeeper-notary}"
SIGN_ID="${SIGN_ID:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' | head -1)}"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Info.plist)

if [ "$1" = "--release" ] && [ -z "$SIGN_ID" ]; then
  echo "No Developer ID Application certificate found; cannot make a release" >&2
  exit 1
fi

rm -rf LidKeeper.app && mkdir -p LidKeeper.app/Contents/MacOS
swiftc -O main.swift -o LidKeeper.app/Contents/MacOS/LidKeeper
cp Info.plist LidKeeper.app/Contents/Info.plist
mkdir -p LidKeeper.app/Contents/Resources && cp icon/AppIcon.icns LidKeeper.app/Contents/Resources/

if [ -n "$SIGN_ID" ]; then
  # Hardened runtime + secure timestamp are required for notarization
  codesign --force --options runtime --timestamp --sign "$SIGN_ID" LidKeeper.app
  echo "Signed with: $SIGN_ID"
else
  codesign --force --sign - LidKeeper.app
  echo "Ad-hoc signed (no Developer ID certificate found)"
fi
codesign --verify --strict --verbose=2 LidKeeper.app

if [ "$1" = "--release" ]; then
  ZIP="LidKeeper-$VERSION.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent LidKeeper.app "$ZIP"
  xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple LidKeeper.app
  # Re-zip so the stapled ticket ships inside the archive
  rm -f "$ZIP" && ditto -c -k --keepParent LidKeeper.app "$ZIP"
  spctl --assess --type execute --verbose LidKeeper.app
  echo "Release: $ZIP  sha256 $(shasum -a 256 "$ZIP" | cut -d' ' -f1)"
fi

[ "$1" = "--install" ] && rm -rf /Applications/LidKeeper.app && cp -R LidKeeper.app /Applications/ && echo "Installed to /Applications"
echo "Build complete"
