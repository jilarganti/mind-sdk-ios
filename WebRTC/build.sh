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
git checkout branch-heads/5481 # Which corresponds to Chromium 110 <https://chromiumdash.appspot.com/branches>
gclient sync -D
# Disable `telephone-event/*` audio payloads.
sed -Ei '' 's/dtmf->second = true/dtmf->second = false/' media/engine/webrtc_voice_engine.cc
# Disable all audio codecs except Opus.
sed -Ei '' 's/<AudioEncoderMultiChannelOpus>,/<AudioEncoderMultiChannelOpus>>();/; /AudioEncoderIsac|AudioEncoderG722|AudioEncoderIlbc|AudioEncoderG711/d' api/audio_codecs/builtin_audio_encoder_factory.cc
sed -Ei '' 's/<AudioDecoderMultiChannelOpus>,/<AudioDecoderMultiChannelOpus>>();/; /AudioDecoderIsac|AudioDecoderG722|AudioDecoderIlbc|AudioDecoderG711/d' api/audio_codecs/builtin_audio_decoder_factory.cc
# Build `WebRTC.xcframework` without debug symbols.
sed -Ei '' '/dsym_full_path/d' ./tools_webrtc/ios/build_ios_libs.py
# Enable support of VP9 video codec.
sed -Ei '' 's/ *LIBVPX_BUILD_VP9 *= *False/LIBVPX_BUILD_VP9 = True/' ./tools_webrtc/ios/build_ios_libs.py
./tools_webrtc/ios/build_ios_libs.py
rm -rf "$WEBRTC_DIRECTORY/WebRTC.xcframework"
cp -a out_ios_libs/WebRTC.xcframework "$WEBRTC_DIRECTORY/"
rm -rf "$WEBRTC_DIRECTORY/build"
