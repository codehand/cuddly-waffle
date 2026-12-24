#!/bin/bash

# Simple packaging script for BrainRot
set -e

APP_NAME="cuddly_waffle"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")

echo "🧇 Cuddly Waffle Simple Packaging"
echo "============================"

# Check if we're in the right directory
if [ ! -f "pubspec.yaml" ]; then
    echo "❌ Error: Run this script from the project root directory"
    exit 1
fi

# Check if app exists
if [ ! -d "build/macos/Build/Products/Release/${APP_NAME}.app" ]; then
    echo "❌ Error: ${APP_NAME}.app not found"
    echo "💡 Run: flutter build macos --release"
    exit 1
fi

echo "✅ Found ${APP_NAME}.app"

# Create release directory
mkdir -p release
echo "✅ Created release directory"

# Archive name
ARCHIVE_NAME="${APP_NAME}_${TIMESTAMP}.tar.gz"
ARCHIVE_PATH="release/${ARCHIVE_NAME}"

echo "📦 Creating archive: $ARCHIVE_NAME"

# Create archive using absolute paths
tar -czf "$ARCHIVE_PATH" -C "build/macos/Build/Products/Release" "${APP_NAME}.app"

echo "✅ Archive created successfully"

# Get file size
ARCHIVE_SIZE=$(ls -lh "$ARCHIVE_PATH" | awk '{print $5}')
echo "📦 Archive size: $ARCHIVE_SIZE"

# Create checksum
echo "🔐 Generating SHA256 checksum..."
shasum -a 256 "$ARCHIVE_PATH" > "release/checksum.txt"

echo "✅ Checksum created"

# Show results
echo ""
echo "📋 Results:"
echo "==========="
ls -lh release/
echo ""
echo "📝 To extract:"
echo "   tar -xzf $ARCHIVE_NAME"
echo ""
echo "📝 To verify:"
echo "   shasum -a 256 -c release/checksum.txt"
