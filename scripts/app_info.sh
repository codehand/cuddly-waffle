# Shared by build_signed.sh and install.sh, which source it from the project root.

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

BUILT="build/macos/Build/Products/Release/$NAME.app"
# Set APPLICATIONS_DIR to try the scripts without touching the real app.
INSTALLED="${APPLICATIONS_DIR:-/Applications}/$NAME.app"

requirement() {
    codesign -d -r- "$1" 2>/dev/null
}

# macOS grants its permissions to whatever meets the signing requirement of the
# app. The ad-hoc signature of a plain "flutter build" is valid too, but its
# requirement is met by that one build only.
check_signature() {
    codesign --verify --deep --strict "$BUILT" || stop "The signature of the build is not valid"
    requirement "$BUILT" | grep -q "certificate leaf" \
        || stop "The build is not signed with a certificate. Run: scripts/build_signed.sh"
    [ ! -e "$INSTALLED" ] || [ "$(requirement "$BUILT")" = "$(requirement "$INSTALLED")" ] \
        || stop "The build has another signing requirement than $INSTALLED, so macOS would ask for all permissions again. If that is all right, move the installed app to the Trash first"
}
