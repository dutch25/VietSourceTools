#!/usr/bin/env bash
set -e

TC_CLANG=/opt/ios-toolchain/host/bin/clang-21
TC_LD=/opt/ios-toolchain/iphone/bin/ld
export PATH="/opt/ios-toolchain/host/bin:/opt/ios-toolchain/iphone/bin:$PATH"

SDK=/opt/sdks/iPhoneOS16.5.sdk
ORT_DIR=/mnt/d/ios/deps/onnxruntime.xcframework/ios-arm64/onnxruntime.framework
SEAG2P_DIR=/mnt/d/ios/deps/sea-g2p

"$TC_CLANG" \
  -x objective-c++ \
  -target arm64-apple-ios14.0 \
  -isysroot "$SDK" \
  -std=c++17 \
  -fobjc-arc \
  -O2 \
  -I"$SEAG2P_DIR/include" \
  -I"$ORT_DIR/Headers" \
  -c src/VieNeuEngine.mm \
  -o /tmp/VieNeuEngine.o

"$TC_CLANG" \
  -target arm64-apple-ios14.0 \
  -isysroot "$SDK" \
  -fobjc-arc \
  -O2 \
  -c src/VietSourceTools.m \
  -o /tmp/VietSourceTools.o

"$TC_CLANG" \
  -target arm64-apple-ios14.0 \
  -isysroot "$SDK" \
  -fuse-ld="$TC_LD" \
  -dynamiclib \
  -install_name @rpath/VietSourceTools.dylib \
  -Wl,-dead_strip \
  -Wl,-undefined,dynamic_lookup \
  /tmp/VietSourceTools.o \
  /tmp/VieNeuEngine.o \
  "$ORT_DIR/onnxruntime" \
  "$SEAG2P_DIR/target/aarch64-apple-ios/release/libsea_g2p_rs.a" \
  -lc++ \
  -lz \
  -framework Foundation \
  -framework CoreGraphics \
  -framework QuartzCore \
  -framework UIKit \
  -framework WebKit \
  -framework AVFoundation \
  -framework CoreMedia \
  -framework MediaPlayer \
  -framework Network \
  -framework Accelerate \
  -framework CoreML \
  -o VietSourceTools.dylib

/opt/ios-toolchain/iphone/bin/strip -x VietSourceTools.dylib || true

if command -v ldid >/dev/null 2>&1; then
  ldid -S VietSourceTools.dylib
fi

ls -lh VietSourceTools.dylib
