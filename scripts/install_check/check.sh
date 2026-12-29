#!/bin/bash
# Runs install.sh for real, with small made-up apps instead of brainrot, and
# looks whether it saved and compared the data of the installed app, also when
# a Debug build has a container with the same bundle ID, as it used to have.
#
#   scripts/install_check/check.sh [root of the project whose scripts are tried]
#
# Only on a runner of GitHub. It opens apps, makes containers, which cannot be
# deleted easily, and leaves preferences behind.
[ "$GITHUB_ACTIONS" = true ] || { echo "Only for a runner of GitHub" >&2; exit 1; }
cd "$(dirname "$0")/../.." || exit 1
HERE=$PWD/scripts/install_check
ROOT=$(cd "${1:-.}" && pwd) || exit 1
WORK=$(mktemp -d)
RUN=$RANDOM

swiftc "$HERE/app.swift" -o "$WORK/app" || exit 1
cat >"$WORK/sandbox" <<'P'
<?xml version="1.0"?><plist version="1.0"><dict><key>com.apple.security.app-sandbox</key><true/></dict></plist>
P
# No certificate here: these are the answers for a signed build.
mkdir "$WORK/bin"
cat >"$WORK/bin/codesign" <<'P'
#!/bin/bash
case "$*" in
    *-r-*) echo "designated => certificate leaf = H\"00\"" ;;
    *) exec /usr/bin/codesign "$@" ;;
esac
P
chmod +x "$WORK/bin/codesign"

# app <place> <bundle ID> [more of Info.plist] [entitlements]
app() {
    mkdir -p "$1/Contents/MacOS" && cp "$WORK/app" "$1/Contents/MacOS/$NAME"
    echo "<?xml version=\"1.0\"?><plist version=\"1.0\"><dict><key>CFBundleIdentifier</key><string>$2</string><key>CFBundleExecutable</key><string>$NAME</string><key>CFBundlePackageType</key><string>APPL</string>$3</dict></plist>" >"$1/Contents/Info.plist"
    /usr/bin/codesign --force -s - ${4:+--entitlements "$4"} "$1" 2>/dev/null
}

wrong() { echo "  WRONG: $*"; }
right() { "${@:2}" || wrong "$1"; }
said() { grep -q "$1" "$OUTPUT"; }
usage() { echo "[{\"who\": \"$1\", \"date\": $(date +%s)000}]"; }
session() { echo "[{\"state\": \"active\", \"startTime\": $(date +%s)000}]"; }

# begin <number>: a project and an Applications folder of its own. The name is
# short, because pgrep knows only 15 letters of it.
begin() {
    NAME=t$RUN-$1
    ID=org.example.$NAME.new
    OLD_ID=org.example.$NAME.old
    BOX=$WORK/$1
    export APPLICATIONS_DIR=$BOX/Applications
    INSTALLED=$APPLICATIONS_DIR/$NAME.app
    OUTPUT=$BOX/output
    SAVED=$HOME/Documents/$NAME-backup-$(date +%Y-%m-%d)/first
    mkdir -p "$APPLICATIONS_DIR" "$BOX/macos/Runner/Configs"
    cp -R "$ROOT/scripts" "$BOX/scripts"
    printf 'PRODUCT_NAME = %s\nPRODUCT_BUNDLE_IDENTIFIER = %s\n' "$NAME" "$ID" >"$BOX/macos/Runner/Configs/AppInfo.xcconfig"
    sed -i '' "s/^OLD_ID=.*/OLD_ID=$OLD_ID/" "$BOX/scripts/app_info.sh"
    build ""
}
build() { app "$BOX/build/macos/Build/Products/Release/$NAME.app" "$ID" "<key>OldID</key><string>$OLD_ID</string><key>Version</key><string>new</string>$1"; }

# installed <bundle ID>: an app that has been used.
installed() {
    app "$INSTALLED" "$1"
    in_app set flutter.app_usage_data "$(usage installed)"
    mkdir -p "$HOME/Library/Application Support/$1"
    echo installed >"$HOME/Library/Application Support/$1/notes.json"
}
in_app() { "$INSTALLED/Contents/MacOS/$NAME" "$@"; }
# debug <bundle ID> <command>...: in the container, which the first one makes.
# macOS moves the preferences of the installed app there then, so this comes
# before `installed`, except in moved_case.
debug() {
    [ -e "$BOX/debug-$1.app" ] || app "$BOX/debug-$1.app" "$1" "" "$WORK/sandbox"
    "$BOX/debug-$1.app/Contents/MacOS/$NAME" "${@:2}"
}
used_debug() { debug "$1" set flutter.app_usage_data "$(usage debug)"; }
start() { open -g "${1:-$INSTALLED}"; sleep 4; }
install() {
    (cd "$BOX" && PATH="$WORK/bin:$PATH" bash scripts/install.sh first) >"$OUTPUT" 2>&1
    CODE=$?
}

value() { plutil -extract "${2//./\\.}" raw "$1" 2>/dev/null; }
is_new() { [ "$(value "$INSTALLED/Contents/Info.plist" Version)" = new ]; }
is_old() { ! is_new; }
none() { [ ! -e "$1" ]; }
ended() { [ "$CODE" = "$1" ]; }

# saved <bundle ID> [running]: all is well, and the backup says so rightly.
saved() {
    right "it ends well, not with $CODE" ended 0
    right "the new app is there" is_new
    right "it says that all data is there" said "all stored data is there"
    local file=$SAVED/$1/data.plist
    value "$file" flutter.app_usage_data | grep -q '"installed"' \
        || wrong "the backup has the records of the installed app, not: $(value "$file" flutter.app_usage_data)"
    [ -z "$2" ] || [ "$(value "$file" flutter.at_quit)" = stored ] \
        || wrong "and what it stored while it quit"
    [ "$(cat "$SAVED/$1/Application Support/notes.json")" = installed ] || wrong "and its files"
    right "the installed app still has its records" records_of installed
}
records_of() { in_app get flutter.app_usage_data | grep -q "\"$1\""; }
# stopped <why>: nothing was changed.
stopped() {
    right "it stops" ended 1
    right "it says why: $1" said "$1"
    right "the app was not replaced" is_old
    right "no backup that is none" none "$SAVED"
}

# The commands for the preferences in README.md, with the made-up IDs.
readme_commands() {
    python3 -I - "$ROOT/README.md" io.github.codehand.brainrot "$ID" com.example.brainrot "$OLD_ID" \
        "<file from the backup>" "$ID/data.plist" "/tmp/brainrot.plist" "$BOX/exported.plist" \
        "~/Desktop/brainrot-since.plist" "$BOX/since.plist" <<'P'
import re, sys
text = open(sys.argv[1]).read().replace("\\\n", " ").replace("&&\n", "&& ")
for old, new in zip(sys.argv[2::2], sys.argv[3::2]):
    text = text.replace(old, new)
print("\n".join(l for l in text.split("\n") if re.match(r"\s*(\[ .* \] && +)?defaults (read|import|export|delete) ", l)))
P
}
# readme_command <word> <words in it>: runs the first of these.
readme_command() {
    (cd "$BOX" && eval "$(readme_commands | grep "defaults $1" | grep "$2" | head -1)") 2>&1
}

CASES=()
# Announces the function that follows.
case_() { CASES+=("$1"); }

for container in none old new both; do
    for how in closed running; do
        # The new ID is installed, or the old one and the new one follows it.
        for version in new old; do case_ "installed_${version}_${container}_${how}"; done
    done
done
installed_case() {
    IFS=_ read -r _ version container how <<<"$1"
    [ $version = new ] && local id=$ID || local id=$OLD_ID
    case $container in old | both) used_debug "$OLD_ID" ;; esac
    case $container in new | both) used_debug "$ID" ;; esac
    installed "$id"
    if [ $how = running ]; then start; else sleep 1; fi
    install
    [ $how = running ] && saved "$id" running || saved "$id"
    [ $container = none ] || [ $container = old ] || debug "$ID" get flutter.app_usage_data | grep -q '"debug"' \
        || wrong "the data of the Debug build is untouched"
}

case_ nothing_at_all
nothing_at_all() {
    install
    right "it ends well" ended 0
    right "it says that there is nothing" said "nothing to save"
    right "the new app is there" is_new
}
case_ nothing_but_debug
nothing_but_debug() {
    used_debug "$ID"; used_debug "$OLD_ID"
    install
    right "it ends well" ended 0
    right "it says that there is nothing" said "nothing to save"
    right "it saves no data of a Debug build" none "$SAVED"
}
case_ deleted_before
deleted_before() {
    # README says how, so that the old data is taken again.
    used_debug "$ID"; installed "$OLD_ID"
    defaults write "$HOME/Library/Preferences/$ID.plist" flutter.app_usage_data gone
    defaults delete "$HOME/Library/Preferences/$ID.plist"
    install
    saved "$OLD_ID"
}
case_ a_session_runs
a_session_runs() {
    used_debug "$ID"; installed "$ID"; debug "$ID" set flutter.focus_sessions "[]"
    start; in_app set flutter.focus_sessions "$(session)"
    install
    stopped "focus session is running"
    pgrep -x "$NAME" >/dev/null || wrong "the app still runs"
}
case_ a_session_only_in_debug
a_session_only_in_debug() {
    used_debug "$ID"; installed "$ID"; start; debug "$ID" set flutter.focus_sessions "$(session)"
    install
    saved "$ID" running
}
case_ data_is_lost
data_is_lost() {
    build "<key>Loses</key><true/>"
    used_debug "$ID"; installed "$ID"
    install
    right "it does not end well" ended 1
    right "it says so" said "missing or changed, see above"
}
case_ damaged_preferences
damaged_preferences() {
    installed "$ID"
    local file=$HOME/Library/Preferences/$ID.plist
    sleep 12
    echo "damaged {{{" >"$file"
    install
    stopped "Cannot read ~/Library/Preferences/$ID.plist"
    [ "$(cat "$file")" = "damaged {{{" ] || wrong "the damaged file is still there"
}
case_ unreadable_old_preferences
unreadable_old_preferences() {
    installed "$ID"
    local file=$HOME/Library/Preferences/$OLD_ID.plist
    echo '<plist version="1.0"><dict><key>flutter.a</key><string>b</string></dict></plist>' >"$file"
    chmod 000 "$file"
    install
    stopped "Cannot read ~/Library/Preferences/$OLD_ID.plist"
}
case_ debug_is_open_too
debug_is_open_too() {
    used_debug "$ID"; installed "$ID"; start; start "$BOX/debug-$ID.app"
    install
    stopped "open more than once"
}
case_ new_debug_is_open_too
new_debug_is_open_too() {
    # With the ID that a Debug build has now.
    installed "$ID"; start; used_debug "$ID.debug"; start "$BOX/debug-$ID.debug.app"
    install
    saved "$ID" running
    lsappinfo find "bundleid=$ID.debug" | grep -q ASN || wrong "the Debug build stays open"
}
case_ only_new_debug_is_open
only_new_debug_is_open() {
    installed "$ID"; used_debug "$ID.debug"; start "$BOX/debug-$ID.debug.app"
    install
    saved "$ID"
    lsappinfo find "bundleid=$ID.debug" | grep -q ASN || wrong "the Debug build stays open"
}
# An old Debug build took the records of the installed app, and that one was
# started since, or not.
for version in new old; do
    for since in "" _and_used; do case_ "moved_$version$since"; done
done
moved_case() {
    local id=$ID commands
    case $1 in moved_old*) id=$OLD_ID ;; esac
    # Until the values are in the file.
    installed "$id"; sleep 12
    debug "$id" set flutter.other debug
    # The app gets the old values from memory until somebody asks for the file.
    ! defaults read "$HOME/Library/Preferences/$id.plist" flutter.app_usage_data 2>/dev/null \
        || wrong "macOS has moved the records, or this case says nothing"
    ! records_of installed || wrong "and the app does not have them any more"
    case $1 in
        *_and_used)
            start; in_app set flutter.app_usage_data "$(usage since)"
            in_app set flutter.only_since since; pkill -x "$NAME"; sleep 1 ;;
    esac
    install
    right "it ends well" ended 0
    right "it says where the records are" said "Library/Containers/$id is from a Debug build"
    pkill -x "$NAME"; sleep 1

    app "$BOX/installed.app" "$id"
    INSTALLED=$BOX/installed.app
    commands=$(readme_commands | grep since.plist)
    commands=${commands//$ID/$id}
    eval "$commands"
    right "the command of README brings them back" records_of installed
    case $1 in
        *_and_used)
            value "$BOX/since.plist" flutter.app_usage_data | grep -q since || wrong "and keeps what was recorded since"
            [ "$(in_app get flutter.only_since)" = since ] || wrong "what only the installed app has stays there" ;;
    esac

    in_app set flutter.app_usage_data "$(usage later)"
    cp "$BOX/since.plist" "$BOX/since_before.plist"
    eval "$commands"
    cmp "$BOX/since_before.plist" "$BOX/since.plist" || wrong "a second run leaves the file on the Desktop alone"
    right "and the app" records_of later
}
case_ readme
readme() {
    # Its commands, as they stand there, with the made-up IDs.
    used_debug "$ID"; used_debug "$OLD_ID"; installed "$ID"
    mkdir -p "$BOX/$ID"
    echo '<plist version="1.0"><dict><key>flutter.app_usage_data</key><string>"backup"</string></dict></plist>' >"$BOX/$ID/data.plist"
    [ "$(readme_commands | wc -l)" -eq 6 ] || wrong "six commands, not: $(readme_commands)"

    readme_command export exported.plist >/dev/null
    grep -q '"installed"\|installed' "$BOX/exported.plist" || wrong "export gives the data of the installed app"
    readme_command delete "$ID.plist"
    [ "$(in_app get flutter.app_usage_data)" = nothing ] || wrong "delete reaches the installed app"
    readme_command import "$ID.plist"
    right "import reaches the installed app" records_of backup

    # The damaged file of 1.0.0 was moved away, and there is a backup of it.
    readme_command read "$OLD_ID.plist" | grep -q "does not exist" || wrong "read does not show the data of the Debug build"
    readme_command import "$OLD_ID.plist"
    readme_command read "$OLD_ID.plist" | grep -q backup || wrong "read shows what import brought"
    app "$BOX/old.app" "$OLD_ID"
    "$BOX/old.app/Contents/MacOS/$NAME" get flutter.app_usage_data | grep -q backup || wrong "import reaches 1.0.0"

    for id in "$ID" "$OLD_ID"; do
        debug "$id" get flutter.app_usage_data | grep -q '"debug"' || wrong "the data of the Debug build is untouched"
    done
}

one() {
    begin "$1"
    case $2 in installed_*) installed_case "$2" ;; moved_*) moved_case "$2" ;; *) "$2" ;; esac >"$BOX/report" 2>&1
    pkill -9 -x "$NAME"
    {
        echo "$2"
        cat "$BOX/report"
        ! grep -q WRONG "$BOX/report" || sed 's/^/    | /' "$OUTPUT"
    } >"$WORK/$1.txt"
}

# install.sh waits 20 seconds each time, so several at once.
number=10
for title in "${CASES[@]}"; do
    number=$((number + 1))
    one $number "$title" &
    [ $((number % 6)) -ne 0 ] || wait
done
wait
cat "$WORK"/[0-9][0-9].txt
WRONG=$(cat "$WORK"/[0-9][0-9].txt | grep -c "WRONG")
DONE=$(ls "$WORK"/[0-9][0-9].txt | wc -l)
[ "$DONE" -eq ${#CASES[@]} ] && [ "$DONE" -gt 25 ] || { echo "Only $DONE of ${#CASES[@]} cases ran"; exit 1; }
if [ "$WRONG" = 0 ]; then echo "${#CASES[@]} cases, all right"; else echo "$WRONG WRONG in ${#CASES[@]} cases"; exit 1; fi
