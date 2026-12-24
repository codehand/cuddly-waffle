#!/bin/bash

# Packs the app that "flutter build macos --release" made into release/, next
# to a checksum. "make package" builds it first.

cd "$(dirname "$0")/.." || exit 1
. scripts/app_info.sh
set -e

[ -d "$BUILT" ] || stop "$BUILT not found. Run: flutter build macos --release"
codesign --verify --deep --strict "$BUILT" || stop "The signature of the build is not valid"

ARCHIVE="${NAME}_$(date +%Y%m%d_%H%M%S).tar.gz"
mkdir -p release

echo "📦 Packing $NAME.app..."
# Without the attributes of this Mac, which other systems unpack as ._ files.
COPYFILE_DISABLE=1 tar --no-xattrs -czf "release/$ARCHIVE" -C "$(dirname "$BUILT")" "$NAME.app"

# The name in the checksum has no folder, so that it can be checked wherever
# the two files were downloaded to.
(cd release && shasum -a 256 "$ARCHIVE" >checksum.txt && shasum -a 256 -c checksum.txt)

UNPACKED=$(mktemp -d)
trap 'rm -rf "$UNPACKED"' EXIT
tar -xzf "release/$ARCHIVE" -C "$UNPACKED"
codesign --verify --deep --strict "$UNPACKED/$NAME.app" || stop "The app in the archive is damaged"

echo "✅ release/$ARCHIVE ($(du -h "release/$ARCHIVE" | cut -f1 | tr -d ' '))"
echo "✅ release/checksum.txt"
