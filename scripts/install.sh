#!/bin/bash

# Installs the app built by scripts/build_signed.sh and starts it. The installed
# app and its data are saved first, to ~/Documents/<app>-backup-<date>/<name>.
# README.md says how to go back to them.
#
# Usage: scripts/install.sh [name of the backup]

usage() {
    echo "Usage: scripts/install.sh [name of the backup]" >&2
    exit 2
}
[ $# -le 1 ] || usage
case "$1" in
    -* | .* | */*) usage ;;
esac

cd "$(dirname "$0")/.." || exit 1
. scripts/app_info.sh

BACKUP="$HOME/Documents/$NAME-backup-$(date +%Y-%m-%d)/${1:-$(date +%Y%m%d_%H%M%S)}"
STAGE=""
WAS_RUNNING=""

data_folder() {
    echo "$HOME/Library/Application Support/$1"
}

is_running() {
    pgrep -x "$NAME" >/dev/null
}

# The process of the app with bundle ID $1, nothing when it does not run.
process_of() {
    local app
    app=$(lsappinfo find "bundleid=$1")
    [ -z "$app" ] || lsappinfo info -only pid "$app" | sed 's/.*=//'
}

# stored_data.py on the records of bundle ID $1.
stored_data() {
    local id=$1
    shift
    defaults export "$id" - | python3 -I scripts/stored_data.py "$@"
}

# However this ends: the old app is in its place unless the new one is, and it
# runs again if it ran before.
finish() {
    if [ -n "$STAGE" ]; then
        if [ ! -e "$INSTALLED" ] && [ -e "$STAGE/old.app" ]; then
            mv "$STAGE/old.app" "$INSTALLED" \
                || { echo "❌ Move the old app back yourself: $STAGE/old.app" >&2; return; }
            echo "The old app is back in its place" >&2
        fi
        rm -rf "$STAGE"
    fi
    [ -z "$WAS_RUNNING" ] || [ ! -e "$INSTALLED" ] || open -g "$INSTALLED"
}
trap finish EXIT

[ -d "$BUILT" ] || stop "Nothing is built. Run: scripts/build_signed.sh"
check_signature
[ ! -e "$BACKUP" ] || stop "$BACKUP exists already"

if is_running; then
    # Either version, or both.
    for id in "$OLD_ID" "$ID"; do
        PROCESS=$(process_of "$id")
        [ -n "$PROCESS" ] || continue
        SESSIONS=$(stored_data "$id" running "$(LC_ALL=C ps -o lstart= -p "$PROCESS")") \
            || stop "Cannot read the focus sessions. Nothing was changed"
        [ "$SESSIONS" = 0 ] || stop "A focus session is running. Nothing was changed"
    done

    echo "Closing $NAME..."
    for id in "$OLD_ID" "$ID"; do
        [ -n "$(process_of "$id")" ] || continue
        # The time limit is for macOS asking whether the terminal may control the app.
        perl -e 'alarm 10; exec @ARGV' osascript -e "tell application id \"$id\" to quit"
    done
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        is_running || break
        sleep 1
    done
    is_running && stop "$NAME does not quit. Nothing was changed. Quit it from the menu bar and try again"
    WAS_RUNNING=yes
fi

has_records() {
    defaults read "$1" >/dev/null 2>&1
}

# The records and files of bundle ID $1, in a folder of that name.
back_up_data() {
    local data
    data=$(data_folder "$1")
    if [ -e "$data" ]; then
        mkdir -p "$BACKUP/$1" && ditto "$data" "$BACKUP/$1/Application Support" \
            && diff -r "$data" "$BACKUP/$1/Application Support" || return 1
    fi
    if has_records "$1"; then
        mkdir -p "$BACKUP/$1" && defaults export "$1" "$BACKUP/$1/data.plist" \
            && stored_data "$1" compare "$BACKUP/$1" "$data" >/dev/null || return 1
    fi
}

# Saves whatever there is, and reads each part back at once.
back_up() {
    mkdir -p "$BACKUP" || return 1
    if [ -e "$INSTALLED" ]; then
        ditto -c -k --keepParent "$INSTALLED" "$BACKUP/$NAME.app.zip" \
            && unzip -tq "$BACKUP/$NAME.app.zip" >/dev/null || return 1
    fi
    back_up_data "$OLD_ID" && back_up_data "$ID"
}

# Whose data the new app has to have afterwards: its own, or what it copies
# from the old ID at its first start.
if has_records "$ID"; then KEPT=$ID; else KEPT=$OLD_ID; fi

if [ -e "$INSTALLED" ] || [ -e "$(data_folder "$OLD_ID")" ] || [ -e "$(data_folder "$ID")" ] \
    || has_records "$OLD_ID" || has_records "$ID"; then
    echo "📦 Saving the installed app and its data..."
    if ! back_up; then
        rm -rf "$BACKUP"
        stop "The backup failed. Nothing was changed"
    fi
    echo "✅ Backup complete and readable: $BACKUP"
else
    echo "First installation, nothing to save"
fi

# The new app is copied next to the old one and checked there. Then two renames
# swap them, so a copy that fails half way never touches the old app.
STAGE=$(mktemp -d "$(dirname "$INSTALLED")/.$NAME.XXXXXX") || stop "Cannot write to $(dirname "$INSTALLED")"
ditto "$BUILT" "$STAGE/new.app" && codesign --verify --deep --strict "$STAGE/new.app" \
    || stop "Copying the new app failed. The old one was not touched"
[ ! -e "$INSTALLED" ] || mv "$INSTALLED" "$STAGE/old.app" || stop "Cannot move the old app"
mv "$STAGE/new.app" "$INSTALLED" || stop "Cannot move the new app to $INSTALLED"
rm -rf "$STAGE"
STAGE=""
WAS_RUNNING=""
echo "✅ Installed: $INSTALLED"

open -g "$INSTALLED"
echo "Started. Looking at it and at its data in 20 seconds..."
sleep 20
is_running || stop "The new app does not run. README.md says how to go back to the backup"
if [ -e "$BACKUP/$KEPT/data.plist" ]; then
    stored_data "$ID" compare "$BACKUP/$KEPT" "$(data_folder "$ID")" \
        || stop "Stored data is missing or changed, see above. README.md says how to go back to the backup"
    echo "✅ $NAME runs, and all stored data is there"
else
    echo "✅ $NAME runs"
fi
