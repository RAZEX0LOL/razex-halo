#!/bin/zsh
set -eu
cd "${0:A:h}"
root="$PWD/build/RazexHalo.app/Contents"
fw="$root/Frameworks/MediaRemoteAdapter.framework"
mkdir -p "$fw/Versions/A/Resources" "$root/Resources"
cd Vendor/MediaRemoteAdapter
cp bin/mediaremote-adapter.pl "$root/Resources/"
cp LICENSE "$root/Resources/MediaRemoteAdapter-LICENSE"
clang -O2 -arch arm64 -arch x86_64 -mmacosx-version-min=13.0 -dynamiclib -fobjc-arc -Iinclude -Isrc src/{adapter,private,utility}/*.m \
  -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name @rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter \
  -o "$fw/Versions/A/MediaRemoteAdapter"
cd "$fw"
ln -sfn A Versions/Current
ln -sfn Versions/Current/Resources Resources
ln -sfn Versions/Current/MediaRemoteAdapter MediaRemoteAdapter
cat > Versions/A/Resources/Info.plist <<'PLIST'
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
<key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleVersion</key><string>1</string>
</dict></plist>
PLIST
