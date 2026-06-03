#!/bin/bash

set -euo pipefail

LABEL="com.dynamic-wallpaper"
BIN_DIR="${DYNAMIC_WALLPAPER_BIN_DIR:-$HOME/.local/bin}"
BIN_PATH="$BIN_DIR/dynamic-wallpaper"
LEGACY_BIN_PATH="/usr/local/bin/dynamic-wallpaper"
PLIST_PATH="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_DIR="$HOME/Library/Logs/dynamic-wallpaper"
TEMP_DIR="${TMPDIR:-/tmp}"
DEFAULTS_DOMAIN="com.jasonwoodland.dynamic-wallpaper"
APP_SUPPORT_DIR="$HOME/Library/Application Support/$DEFAULTS_DOMAIN"

echo "Uninstalling Dynamic Wallpaper..."

if [ -f "$PLIST_PATH" ]; then
    echo "Unloading LaunchAgent..."
    launchctl bootout "gui/$(id -u)" "$PLIST_PATH" 2>/dev/null || launchctl unload "$PLIST_PATH" 2>/dev/null || true
    rm -f "$PLIST_PATH"
fi

if [ -f "$BIN_PATH" ]; then
    echo "Removing executable: $BIN_PATH"
    rm -f "$BIN_PATH"
fi

if [ -f "$LEGACY_BIN_PATH" ]; then
    echo "Removing legacy executable: $LEGACY_BIN_PATH"
    sudo rm -f "$LEGACY_BIN_PATH"
fi

echo "Cleaning logs and temporary tiled wallpapers..."
rm -rf "$LOG_DIR" "$APP_SUPPORT_DIR/Tiled Wallpapers"
rm -f /tmp/dynamic-wallpaper.log /tmp/dynamic-wallpaper.err
find "$TEMP_DIR" -maxdepth 1 -type f \( -name 'tiled_wallpaper_*.png' -o -name 'Dynamic Wallpaper*.png' \) -delete 2>/dev/null || true

echo "Uninstallation complete!"
echo ""
echo "Note: Wallpaper preferences are preserved in UserDefaults domain $DEFAULTS_DOMAIN."
echo "To remove them, run:"
echo "  defaults delete $DEFAULTS_DOMAIN"
echo ""
echo "Older versions may have saved bare keys in the launcher host domain or com.apple.dt.Xcode; those keys are ignored after migration."
