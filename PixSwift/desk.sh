#!/bin/zsh
# 打包 Mac 桌宠：编译、装上叫声、签名，放在项目根目录
set -e; cd ${0:h}; swift build -c release --product desk > /dev/null; A=../皮克斯桌宠.app; rm -rf $A; mkdir -p $A/Contents/MacOS $A/Contents/Resources; cp .build/release/desk $A/Contents/MacOS/Pix; cp -R ../Cat/voice $A/Contents/Resources/voice
cat > $A/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict><key>CFBundleExecutable</key><string>Pix</string><key>CFBundleIdentifier</key><string>local.xjt.PixDesk.app</string><key>CFBundleName</key><string>皮克斯</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0</string><key>LSMinimumSystemVersion</key><string>14.0</string><key>LSUIElement</key><true/><key>NSHighResolutionCapable</key><true/></dict></plist>
P
codesign -s - --force $A 2>/dev/null; echo 打包好了
