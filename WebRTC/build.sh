#!/bin/bash

set -e

if ! xcodebuild -version &> /dev/null; then
    echo "To build WebRTC framework you should install XCode first" 1>&2
    exit 1
fi

WEBRTC_DIRECTORY="$PWD/$(dirname "$0")"

mkdir -p build/webrtc_ios
git clone https://chromium.googlesource.com/chromium/tools/depot_tools.git build/depot_tools
export PATH="$PWD/build/depot_tools:$PATH"
cd build/webrtc_ios
fetch --nohooks webrtc_ios
cd src
git checkout branch-heads/4147 # Which corresponds to Chromium 84 <https://chromiumdash.appspot.com/branches>
gclient sync -D
./tools_webrtc/ios/build_ios_libs.py
rm -rf "$WEBRTC_DIRECTORY/WebRTC.framework"
cp -a out_ios_libs/WebRTC.framework "$WEBRTC_DIRECTORY/"
rm -rf "$WEBRTC_DIRECTORY/build"
