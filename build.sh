#!/bin/bash
# 编译并打包 LidKeeper.app；加 --install 则复制到 /Applications
set -e
cd "$(dirname "$0")"
rm -rf LidKeeper.app && mkdir -p LidKeeper.app/Contents/MacOS
swiftc -O main.swift -o LidKeeper.app/Contents/MacOS/LidKeeper
cp Info.plist LidKeeper.app/Contents/Info.plist
mkdir -p LidKeeper.app/Contents/Resources && cp icon/AppIcon.icns LidKeeper.app/Contents/Resources/
codesign --force --sign - LidKeeper.app
[ "$1" = "--install" ] && rm -rf /Applications/LidKeeper.app && cp -R LidKeeper.app /Applications/ && echo "已安装到 /Applications"
echo "构建完成"
