#!/bin/sh
# Compares what InputActivitySampler accumulates with a direct before-and-
# after reading of the same counters, and prints its CPU use. See main.swift.
set -e
cd "$(dirname "$0")"
swiftc -O -target arm64-apple-macos12.0 -o /tmp/brainrot_input_check \
  main.swift ../Runner/InputActivitySampler.swift -framework AppKit
exec /tmp/brainrot_input_check "$@"
