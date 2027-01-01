#!/bin/zsh
# 把 PixSwift 编成一份给手机链接的库，放在 lib/。改了 PixSwift 就先跑这个再编工程
set -e; H=${0:a:h}; cd $H; rsync -a --delete --delete-excluded --exclude '*.mp3' ../Cat/voice/ voice/; # 录音跟着 Cat/voice 走
 T=${TMPDIR:-/tmp}/pixios; mkdir -p $T/src; rsync -a --delete ../PixSwift/Sources ../PixSwift/Package.swift $T/src/
cd $T/src; nice swift build -c release --triple arm64-apple-ios17.0 --sdk $(xcrun --sdk iphoneos --show-sdk-path) --scratch-path $T/build --target PixRoom 2>&1 | grep -E "error|Build" | sort -u | head -20
L=$H/lib; rm -rf $L; mkdir -p $L; B=$T/build/arm64-apple-ios/release; cp -R $B/Modules/*.swiftmodule $L/; libtool -static -o $L/libPix.a $B/{PixCore,PixBody,PixCat,PixArt,PixRoom}.build/*.o; ls -la $L | awk '{print $5,$9}'
