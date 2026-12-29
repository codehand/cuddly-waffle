#!/bin/sh
# Tries DataMove, which brings the data of the old bundle id to the new one,
# on made-up data. See main.swift. guards.py shows that it notices when a
# guard is missing.
#
#   ./check.sh [folder with other Swift files instead of ../Runner]
set -e
cd "$(dirname "$0")"
from=${1:-../Runner}
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
swiftc -target arm64-apple-macos12.0 -o "$folder/data_move_check" main.swift \
  "$from/DataMove.swift" "$from/DataMoveAtStart.swift" \
  "$from/MenuBarPanelView.swift" -framework AppKit
"$folder/data_move_check"
