#!/bin/bash

# Fails when a built app carries com.apple.security.get-task-allow, which is
# for debugging. Xcode adds it to a local build by itself, unless
# CODE_SIGN_INJECT_BASE_ENTITLEMENTS is NO, as it is for Release.
#
# Usage: scripts/check_entitlements.sh [app, otherwise the release build]

APP=$1
[ -z "$APP" ] || APP=$(cd "$APP" 2>/dev/null && pwd) || { echo "❌ Error: $1 not found" >&2; exit 1; }

cd "$(dirname "$0")/.." || exit 1
. scripts/app_info.sh
APP=${APP:-$BUILT}

# An app without a signature or without entitlements gives plutil nothing to
# read. That has to stop here too, not pass as "not found".
ENTITLEMENTS=$(codesign -d --entitlements - --xml "$APP" 2>/dev/null | plutil -p - 2>/dev/null) \
    || stop "Cannot read the entitlements of $APP"
echo "$ENTITLEMENTS"

case "$ENTITLEMENTS" in
    *'"com.apple.security.get-task-allow"'*)
        stop "$APP has com.apple.security.get-task-allow. Is CODE_SIGN_INJECT_BASE_ENTITLEMENTS still NO for Release?" ;;
esac
echo "✅ No com.apple.security.get-task-allow in $APP"
