#!/bin/bash

echo "Uninstalling Dynamic Wallpaper..."

PLIST_PATH="$HOME/Library/LaunchAgents/com.dynamic-wallpaper.plist"

# Unload the LaunchAgent
if [ -f "$PLIST_PATH" ]; then
    echo "Unloading LaunchAgent..."
    launchctl unload "$PLIST_PATH" 2>/dev/null || true
    rm "$PLIST_PATH"
fi

# Remove executable
if [ -f "/usr/local/bin/dynamic-wallpaper" ]; then
    echo "Removing executable..."
    sudo rm /usr/local/bin/dynamic-wallpaper
fi

# Clean up logs
rm -f /tmp/dynamic-wallpaper.log
rm -f /tmp/dynamic-wallpaper.err

echo "Uninstallation complete!"
echo ""
echo "Note: Your wallpaper preferences are still saved in UserDefaults."
echo "To remove them, run:"
echo "  defaults delete com.apple.dt.Xcode LightModeWallpaper"
echo "  defaults delete com.apple.dt.Xcode DarkModeWallpaper"
echo "  defaults delete com.apple.dt.Xcode LightModeDisplayOption"
echo "  defaults delete com.apple.dt.Xcode DarkModeDisplayOption"
