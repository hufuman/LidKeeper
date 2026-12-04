#!/bin/bash
# Build and package LidKeeper.app; pass --install to also copy it to /Applications
set -e
cd "$(dirname "$0")"
rm -rf LidKeeper.app && mkdir -p LidKeeper.app/Contents/MacOS
swiftc -O main.swift -o LidKeeper.app/Contents/MacOS/LidKeeper
cp Info.plist LidKeeper.app/Contents/Info.plist
mkdir -p LidKeeper.app/Contents/Resources && cp icon/AppIcon.icns LidKeeper.app/Contents/Resources/
codesign --force --sign - LidKeeper.app
[ "$1" = "--install" ] && rm -rf /Applications/LidKeeper.app && cp -R LidKeeper.app /Applications/ && echo "Installed to /Applications"
echo "Build complete"
