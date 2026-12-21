#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
swiftc -target "${CPU:-$(uname -m)}-apple-macos13.0" -swift-version 6 Sources/Core.swift Tests/Smoke.swift -o build/smoke
if command -v ffmpeg >/dev/null; then
  ffmpeg -loglevel error -y -f lavfi -i color=blue:s=320x240:d=1 -f lavfi -i sine=duration=1 -c:v h264_videotoolbox -c:a aac build/fixture.mov
  build/smoke build/fixture.mov
else
  build/smoke
fi
swiftc -target "${CPU:-$(uname -m)}-apple-macos13.0" -swift-version 6 Sources/{Core,Ring,Island,Widgets}.swift Tests/IslandSmoke.swift -o build/island-smoke
build/island-smoke
if [[ -d build/RazexHalo.app ]]; then swift Tests/Localization.swift; fi

if command -v bun >/dev/null; then bun scripts/site-assets.mjs --check; fi
