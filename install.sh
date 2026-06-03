#!/bin/bash

set -e

echo "Installing Dynamic Wallpaper..."

# Build the Swift executable
echo "Building executable..."
swift build -c release

# Copy executable to /usr/local/bin
echo "Installing executable to /usr/local/bin..."
sudo cp .build/release/dynamic-wallpaper /usr/local/bin/

# Re-sign after copying. Some macOS versions reject SwiftPM's linker-signed
# executable from /usr/local/bin with "Taskgated Invalid Signature" unless
# it is signed in its final location.
echo "Signing installed executable..."
sudo codesign --force --sign - /usr/local/bin/dynamic-wallpaper

# Copy LaunchAgent plist
PLIST_PATH="$HOME/Library/LaunchAgents/com.dynamic-wallpaper.plist"
echo "Installing LaunchAgent..."
mkdir -p "$HOME/Library/LaunchAgents"
cp com.dynamic-wallpaper.plist "$PLIST_PATH"

# Unload if already running
launchctl unload "$PLIST_PATH" 2>/dev/null || true

# Load the LaunchAgent
echo "Loading LaunchAgent..."
launchctl load "$PLIST_PATH"

echo ""
echo "Installation complete!"
echo ""
echo "Next steps:"
echo "1. Configure your wallpapers:"
echo "   dynamic-wallpaper --configure --light-wallpaper ~/path/to/light.jpg --light-option fill"
echo "   dynamic-wallpaper --configure --dark-wallpaper ~/path/to/dark.jpg --dark-option fill"
echo ""
echo "2. Check status:"
echo "   dynamic-wallpaper --status"
echo ""
echo "3. Apply wallpaper manually:"
echo "   dynamic-wallpaper --apply"
echo ""
echo "Logs are available at:"
echo "  /tmp/dynamic-wallpaper.log"
echo "  /tmp/dynamic-wallpaper.err"
