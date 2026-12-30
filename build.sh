#!/usr/bin/env bash
set -e

TC_CLANG=/opt/ios-toolchain/host/bin/clang-21
TC_LD=/opt/ios-toolchain/iphone/bin/ld
export PATH="/opt/ios-toolchain/host/bin:/opt/ios-toolchain/iphone/bin:$PATH"

"$TC_CLANG" \
  -target arm64-apple-ios14.0 \
  -isysroot /opt/sdks/iPhoneOS16.5.sdk \
  -fuse-ld="$TC_LD" \
  -dynamiclib \
  -fobjc-arc \
  -O2 \
  -install_name @rpath/VietSourceTools.dylib \
  -framework Foundation \
  -framework CoreGraphics \
  -framework QuartzCore \
  -framework UIKit \
  -framework WebKit \
  -framework AVFoundation \
  -framework CoreMedia \
  -framework MediaPlayer \
  -framework Network \
  src/VietSourceTools.m \
  -o VietSourceTools.dylib

if command -v ldid >/dev/null 2>&1; then
  ldid -S VietSourceTools.dylib
fi

ls -lh VietSourceTools.dylib
