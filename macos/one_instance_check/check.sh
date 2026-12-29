#!/bin/sh
# Tries OneInstance, which decides which copy of the app runs, in real
# processes on made-up files. See main.swift. guards.py shows that it notices
# when a guard is missing.
#
#   ./check.sh [folder with other Swift files instead of ../Runner]
set -e
cd "$(dirname "$0")"
from=${1:-../Runner}
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
swiftc -target arm64-apple-macos12.0 -o "$folder/one_instance_check" main.swift \
  "$from/OneInstance.swift" "$from/OneInstanceAtStart.swift" \
  "$from/DataMove.swift" "$from/DataMoveAtStart.swift" \
  "$from/MenuBarPanelView.swift" -framework AppKit
"$folder/one_instance_check"
