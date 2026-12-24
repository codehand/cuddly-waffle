#!/bin/bash

# Builds the release app and signs it with the Apple Development identity of
# this Mac. Installs nothing; scripts/install.sh does that.

cd "$(dirname "$0")/.." || exit 1
. scripts/app_info.sh

IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')
[ -n "$IDENTITY" ] || stop "No Apple Development identity. Create one in Xcode: Settings > Accounts > Manage Certificates"

echo "🔨 Building $NAME..."
flutter build macos --release || stop "The build failed"

echo "🔐 Signing..."
for framework in "$BUILT"/Contents/Frameworks/*; do
    codesign --force --timestamp=none --sign "$IDENTITY" "$framework" || stop "Cannot sign $framework"
done
codesign --force --timestamp=none --entitlements macos/Runner/Release.entitlements \
    --sign "$IDENTITY" "$BUILT" || stop "Cannot sign $BUILT"
check_signature

echo "✅ Built and signed: $BUILT"
echo "💡 To install it: scripts/install.sh"
