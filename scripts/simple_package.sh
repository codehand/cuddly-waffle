#!/bin/bash

# Packs the app that "flutter build macos --release" made into release/, next
# to a checksum. "make package" builds it first.

cd "$(dirname "$0")/.." || exit 1
. scripts/app_info.sh
set -e

# When the app looks into the data of another app, macOS asks its owner and
# shows the reason the app gives, which it reads from the app itself: from
# InfoPlist.strings in the language of the Mac. Xcode leaves such a file out
# without a word once the project no longer lists it, and macOS then asks
# without a reason. So every language the app names has to have it in the
# app, letter for letter as in macos/Runner.
check_reason() {
    local key=NSAppDataUsageDescription app=$1 languages language wanted found
    languages=$(plutil -extract CFBundleLocalizations xml1 -o - "$app/Contents/Info.plist" \
        | sed -n 's|.*<string>\(.*\)</string>.*|\1|p')
    [ -n "$languages" ] || stop "$app names no languages"
    plutil -extract "$key" raw "$app/Contents/Info.plist" >/dev/null \
        || stop "$app has no $key in its Info.plist"
    for language in $languages; do
        wanted=$(plutil -extract "$key" raw "macos/Runner/$language.lproj/InfoPlist.strings") \
            || stop "macos/Runner/$language.lproj/InfoPlist.strings has no $key"
        found=$(plutil -extract "$key" raw "$app/Contents/Resources/$language.lproj/InfoPlist.strings") \
            || stop "$app has no $key in $language. Is $language.lproj/InfoPlist.strings in the Xcode project?"
        [ "$found" = "$wanted" ] || stop "$app has another $key in $language than macos/Runner"
    done
    echo "✅ The reason for the question of macOS is in the app:" $languages
}

[ -d "$BUILT" ] || stop "$BUILT not found. Run: flutter build macos --release"
codesign --verify --deep --strict "$BUILT" || stop "The signature of the build is not valid"
check_id "$BUILT"
check_reason "$BUILT"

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
check_id "$UNPACKED/$NAME.app"
check_reason "$UNPACKED/$NAME.app"

echo "✅ release/$ARCHIVE ($(du -h "release/$ARCHIVE" | cut -f1 | tr -d ' '))"
echo "✅ release/checksum.txt"
