#!/bin/sh
# Renders the menu bar panel and item into rendered/, or shows a live status
# item with --run. See main.swift.
set -e
cd "$(dirname "$0")"
swiftc -O -target arm64-apple-macos12.0 -o /tmp/brainrot_menu_preview \
  main.swift ../Runner/MenuBarPanelView.swift -framework Cocoa
exec /tmp/brainrot_menu_preview "${@:-rendered}"
