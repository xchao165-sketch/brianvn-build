#!/bin/bash
# Build PHANTOM-Aim.ipa unsigned — chạy trên máy có Xcode.
# Dùng: ./build-ipa.sh
set -euo pipefail

cd "$(dirname "$0")"

echo "==> sinh project"
python3 tools/gen_pbxproj.py

echo "==> build"
xcodebuild \
  -project PHANTOM-Aim.xcodeproj \
  -scheme PHANTOMAim \
  -sdk iphoneos \
  -configuration Release \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="" \
  | tee build.log | tail -40

APP="build/Build/Products/Release-iphoneos/PHANTOM.app"
if [ ! -d "$APP" ]; then
  echo "!! không thấy $APP — xem build.log"
  exit 1
fi

rm -rf Payload PHANTOM-Aim.ipa
mkdir -p Payload
cp -R "$APP" Payload/
zip -qry PHANTOM-Aim.ipa Payload

echo "==> xong: $(pwd)/PHANTOM-Aim.ipa ($(du -h PHANTOM-Aim.ipa | cut -f1))"
echo "    cài: Sideloadly / AltStore / TrollStore"
