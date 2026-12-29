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

# Not by the name: a Debug build has the same, and may stay open.
is_running() {
    [ -n "$(processes_of "$OLD_ID")$(processes_of "$ID")" ] \
        || ps -axo comm= | grep -qF "$INSTALLED/Contents/MacOS/"
}

# The processes of the app with bundle ID $1, nothing when it does not run.
processes_of() {
    local app
    for app in $(lsappinfo find "bundleid=$1" | grep -o 'ASN:[^ :]*'); do
        lsappinfo info -only pid "$app" | sed 's/.*=//'
    done
}

# Writes the preferences of the installed app with bundle ID $1 to the file $2.
#
# `defaults` gets the file and not the ID: once a Debug build with that ID has
# run on this Mac, the ID means the container of that build. With the file it
# still asks macOS, which knows what the app stored a moment ago and the file
# does not.
#
# For a file that cannot be read it would give nothing and no error, and macOS
# takes a damaged one away. So the file is looked at first.
export_preferences() {
    local file="$HOME/Library/Preferences/$1.plist"
    for _ in 1 2 3 4 5 6 7 8; do
        if [ -e "$file" ]; then
            plutil -lint -s "$file" >&2 || return 1
        fi
        defaults export "$file" "$2" || return 1
        # Deleted values are in the file for a few seconds more.
        [ ! -e "$file" ] || has_values "$2" || ! has_values "$file" || { sleep 2; continue; }
        return 0
    done
    echo "macOS does not give the values in $file" >&2
    return 1
}

has_values() {
    plutil -convert xml1 -o - "$1" | grep -q "<key>"
}

# stored_data.py on the records of bundle ID $1.
stored_data() {
    local id=$1 now result
    shift
    now=$(mktemp) || return 1
    export_preferences "$id" "$now" && python3 -I scripts/stored_data.py "$@" <"$now"
    result=$?
    rm -f "$now"
    return $result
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
        PROCESS=$(processes_of "$id")
        [ -n "$PROCESS" ] || continue
        # Otherwise it is not clear since when the installed one runs.
        [ "$(echo "$PROCESS" | wc -l)" -eq 1 ] \
            || stop "$NAME is open more than once, perhaps as an old Debug build. Nothing was changed. Quit all but the installed one and try again"
        SESSIONS=$(stored_data "$id" running "$(LC_ALL=C ps -o lstart= -p "$PROCESS")") \
            || stop "Cannot read the focus sessions. Nothing was changed"
        [ "$SESSIONS" = 0 ] || stop "A focus session is running. Nothing was changed"
    done

    echo "Closing $NAME..."
    for id in "$OLD_ID" "$ID"; do
        [ -n "$(processes_of "$id")" ] || continue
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

# The bundle IDs that have records. Stops when that cannot be told: "none"
# would mean that nothing is saved.
WITH_RECORDS=" "
for id in "$OLD_ID" "$ID"; do
    ANSWER=$(stored_data "$id" any) \
        || stop "Cannot read ~/Library/Preferences/$id.plist. Nothing was changed. README.md says what to do about it"
    [ "$ANSWER" = no ] || WITH_RECORDS="$WITH_RECORDS$id "
done

# Debug builds used to have the ID of the installed app. At the first start of
# one, macOS moved the preferences of the installed app into its container.
for id in "$OLD_ID" "$ID"; do
    [ ! -d "$HOME/Library/Containers/$id" ] \
        || echo "⚠️  ~/Library/Containers/$id is from a Debug build and is not saved. If the installed app has lost records, they may be there: see \"Work on the code\" in README.md"
done

has_records() {
    case "$WITH_RECORDS" in *" $1 "*) return 0 ;; *) return 1 ;; esac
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
        mkdir -p "$BACKUP/$1" && export_preferences "$1" "$BACKUP/$1/data.plist" \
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
