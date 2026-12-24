# Cuddly Waffle Build & Package Makefile

.PHONY: help build build-signed install package quick-package clean release

# Default target
help:
	@echo "🧇 Cuddly Waffle Build Commands"
	@echo "========================="
	@echo ""
	@echo "📱 Build Commands:"
	@echo "  make build          - Build release app"
	@echo "  make debug          - Run in debug mode"
	@echo "  make web            - Run on web"
	@echo ""
	@echo "📥 Install Commands:"
	@echo "  make build-signed   - Build release app and sign it for this Mac"
	@echo "  make install        - Back up the installed app and its data, then replace it"
	@echo "                        (BACKUP=<name> names the backup)"
	@echo ""
	@echo "📦 Package Commands:"
	@echo "  make package        - Full package with checksums"
	@echo "  make quick-package  - Quick package"
	@echo "  make release        - Build + Package"
	@echo ""
	@echo "🧹 Utility Commands:"
	@echo "  make clean          - Clean build files"
	@echo "  make deps           - Get dependencies"

# Build commands
build:
	@echo "🔨 Building release app..."
	flutter build macos --release
	@echo "✅ Build completed!"

debug:
	@echo "🐛 Running in debug mode..."
	flutter run -d macos

web:
	@echo "🌐 Running on web..."
	flutter run -d chrome

# Install commands
build-signed:
	./scripts/build_signed.sh

install:
	./scripts/install.sh "$(BACKUP)"

# Package commands
package: build
	@echo "📦 Creating full package..."
	chmod +x scripts/package_release.sh
	./scripts/package_release.sh

quick-package: build
	@echo "📦 Creating quick package..."
	chmod +x scripts/quick_package.sh
	./scripts/quick_package.sh

release: package
	@echo "🎉 Release ready!"
	@ls -la release/

# Utility commands
clean:
	@echo "🧹 Cleaning build files..."
	flutter clean
	rm -rf release/
	@echo "✅ Clean completed!"

deps:
	@echo "📥 Getting dependencies..."
	flutter pub get
	@echo "✅ Dependencies updated!"

# Show build info
info:
	@echo "📋 Build Information"
	@echo "==================="
	@echo "Flutter version:"
	@flutter --version
	@echo ""
	@echo "App structure:"
	@ls -la build/macos/Build/Products/Release/ 2>/dev/null || echo "No release build found"
