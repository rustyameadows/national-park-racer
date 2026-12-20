#!/bin/bash
# Use this Mac's full Xcode without changing the selected developer directory.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodebuild -version
xcrun swift --version
if ! xcrun --no-cache --toolchain Metal metal --version; then
  xcodebuild -downloadComponent MetalToolchain
  xcrun --no-cache --toolchain Metal metal --version
fi
for file in cast.json textures.json JOTR-skull.json JOTR-region.json JOTR-kit.json JOTR-stands.json JOTR-walk.json OLYM-walk.json YOSE-walk.json ../support/index.json pages; do
  if [[ ! -e ../web/gpu/bundles/$file ]]; then
    echo "Missing web/gpu/bundles/$file. Fetch the WebGPU asset commit." >&2
    exit 1
  fi
done
# Rebuilding offline pose and acting data is the only operation requiring Godot.
if [[ ${1:-} == --with-godot ]]; then
  if [[ ! -x .build/Godot.app/Contents/MacOS/Godot ]]; then
    mkdir -p .build
    archive=.build/Godot_v4.5.1-stable_macos.universal.zip
    curl -fL --retry 3 -o "$archive" "https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_macos.universal.zip"
    echo "65c27959d02aaacfc131ec7ecb90179ba8045200cb02982bf2be96d117010b8a  $archive" | shasum -a 256 -c -
    ditto -x -k "$archive" .build/
  fi
  .build/Godot.app/Contents/MacOS/Godot --version
fi
echo "Ready. Run apple/Tools/build.sh from the repository root."
