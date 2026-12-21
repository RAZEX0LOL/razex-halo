#!/bin/zsh
set -eu
cd "${0:A:h}"
bundle="$PWD/build/RazexHalo.app"
mkdir -p "$bundle/Contents/MacOS"
export MACOSX_DEPLOYMENT_TARGET=13.0
for cpu in arm64 x86_64; do
  swiftc -swift-version 6 -target "$cpu-apple-macos13.0" -O Sources/*.swift -o "build/RazexHalo-$cpu"
done
lipo -create build/RazexHalo-{arm64,x86_64} -output "$bundle/Contents/MacOS/RazexHalo"
zsh media.sh
cp Info.plist "$bundle/Contents/"
cp -R Resources/*.lproj "$bundle/Contents/Resources/"
sign=(-s -)
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  sign=(-s "$SIGN_IDENTITY" --options runtime --timestamp)
fi
codesign --force "${sign[@]}" "$bundle/Contents/Frameworks/MediaRemoteAdapter.framework"
codesign --force "${sign[@]}" "$bundle"
codesign --verify --deep --strict --verbose "$bundle"
for binary in "$bundle/Contents/MacOS/RazexHalo" "$bundle/Contents/Frameworks/MediaRemoteAdapter.framework/MediaRemoteAdapter"; do
  archs=$(lipo -archs "$binary")
  [[ "$archs" == *arm64* && "$archs" == *x86_64* ]] || exit 1
  lipo -info "$binary"
  xcrun vtool -show-build "$binary" | grep minos
done
