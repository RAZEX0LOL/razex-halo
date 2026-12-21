#!/bin/zsh
set -eu
cd "${0:A:h}"
./build.sh
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
name="RazexHalo-$version-universal.dmg"
stage=$(mktemp -d "$PWD/build/dmg.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
ditto build/RazexHalo.app "$stage/RazexHalo.app"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname RazexHalo -srcfolder "$stage" -fs HFS+ -format UDZO "build/$name"
cd build
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
  codesign --force --timestamp -s "$SIGN_IDENTITY" "$name"
  codesign --verify --verbose "$name"
  if [[ -n "${NOTARY_PROFILE:-}" ]]; then
    xcrun notarytool submit "$name" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$name"
    xcrun stapler validate "$name"
  fi
fi
hdiutil verify -quiet "$name"
shasum -a 256 "$name" | tee "$name.sha256"
