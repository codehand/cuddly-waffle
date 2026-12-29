# Shared by the other scripts, which source it from the project root.

stop() {
    echo "❌ Error: $*" >&2
    exit 1
}

app_info() {
    sed -n "s/^$1 *= *//p" macos/Runner/Configs/AppInfo.xcconfig
}

NAME=$(app_info PRODUCT_NAME)
ID=$(app_info PRODUCT_BUNDLE_IDENTIFIER)
[ -n "$NAME" ] && [ -n "$ID" ] || stop "No name or bundle ID in macos/Runner/Configs/AppInfo.xcconfig"

# The bundle ID up to version 1.0.0. The app copies its data to the new one at
# its first start; see macos/Runner/DataMove.swift.
OLD_ID=com.example.brainrot

BUILT="build/macos/Build/Products/Release/$NAME.app"
# Set APPLICATIONS_DIR to try the scripts without touching the real app.
INSTALLED="${APPLICATIONS_DIR:-/Applications}/$NAME.app"

# The bundle ID of the installed app, nothing without one.
installed_id() {
    plutil -extract CFBundleIdentifier raw "$INSTALLED/Contents/Info.plist" 2>/dev/null
}

# macOS finds the data of an app by its bundle ID, so an app with that of Debug
# would start without any.
check_id() {
    [ "$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2>/dev/null)" = "$ID" ] \
        || stop "$1 does not have the bundle ID $ID"
}

requirement() {
    codesign -d -r- "$1" 2>/dev/null
}

# macOS grants its permissions to whatever meets the signing requirement of the
# app. The ad-hoc signature of a plain "flutter build" is valid too, but its
# requirement is met by that one build only.
check_signature() {
    check_id "$BUILT"
    codesign --verify --deep --strict "$BUILT" || stop "The signature of the build is not valid"
    requirement "$BUILT" | grep -q "certificate leaf" \
        || stop "The build is not signed with a certificate. Run: scripts/build_signed.sh"
    # An app with the old ID never has the same requirement, because the ID is
    # part of it. macOS asks for the permissions of the new one in any case.
    [ "$(installed_id)" != "$OLD_ID" ] || return 0
    [ ! -e "$INSTALLED" ] || [ "$(requirement "$BUILT")" = "$(requirement "$INSTALLED")" ] \
        || stop "The build has another signing requirement than $INSTALLED, so macOS would ask for all permissions again. If that is all right, move the installed app to the Trash first"
}
