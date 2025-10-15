# macOS Dynamic Wallpaper

A macOS LaunchAgent that automatically switches your desktop wallpaper when you toggle between light and dark mode.

## Features

- Automatically listens for `AppleInterfaceThemeChangedNotification`
- Sets different wallpapers for light and dark modes
- Supports multiple display options: tile, stretch, fit, fill, center
- Configurable via command line using UserDefaults
- Works across multiple monitors
- Runs as a background LaunchAgent

## Requirements

- macOS 11.0 or later
- Swift 5.9 or later
- Xcode Command Line Tools

## Installation

1. Clone this repository:
```bash
git clone https://github.com/jasonwoodland/macos-dynamic-wallpaper.git
cd macos-dynamic-wallpaper
```

2. Run the installation script:
```bash
./install.sh
```

This will:
- Build the Swift executable
- Install it to `/usr/local/bin/dynamic-wallpaper`
- Install and load the LaunchAgent

## Configuration

Configure your wallpapers using the command line:

```bash
# Set light mode wallpaper
dynamic-wallpaper --configure --light-wallpaper ~/Pictures/light.jpg --light-option fill

# Set dark mode wallpaper
dynamic-wallpaper --configure --dark-wallpaper ~/Pictures/dark.jpg --dark-option fill
```

### Display Options

Available display options for `--light-option` and `--dark-option`:

- `tile` - Tiles the image across the screen
- `stretch` - Stretches the image to fill the screen (may distort)
- `fit` - Fits the entire image on screen (may show borders)
- `fill` - Fills the screen while maintaining aspect ratio (recommended)
- `center` - Centers the image at its native size

## Usage

### Configure Wallpapers

```bash
# Configure both light and dark wallpapers at once
dynamic-wallpaper --configure \
  --light-wallpaper ~/Pictures/light.jpg \
  --dark-wallpaper ~/Pictures/dark.jpg \
  --light-option fill \
  --dark-option fill
```

### Check Current Configuration

```bash
dynamic-wallpaper --status
```

### Manually Apply Wallpaper

```bash
dynamic-wallpaper --apply
```

This applies the appropriate wallpaper based on your current system appearance.

### View Logs

```bash
# Standard output
tail -f /tmp/dynamic-wallpaper.log

# Error output
tail -f /tmp/dynamic-wallpaper.err
```

## How It Works

1. The LaunchAgent runs the `dynamic-wallpaper` executable at login and keeps it running
2. The program listens for `AppleInterfaceThemeChangedNotification` from macOS
3. When the notification is received (when you toggle dark/light mode), it:
   - Checks the current system appearance
   - Retrieves the appropriate wallpaper path and display option from UserDefaults
   - Applies the wallpaper to all connected displays

## Uninstallation

```bash
./uninstall.sh
```

This will:
- Unload and remove the LaunchAgent
- Remove the executable from `/usr/local/bin`
- Clean up log files

Note: Your wallpaper preferences in UserDefaults will be preserved. To remove them, follow the instructions shown after uninstallation.

## Troubleshooting

### LaunchAgent not starting

Check if it's loaded:
```bash
launchctl list | grep dynamic-wallpaper
```

Manually load it:
```bash
launchctl load ~/Library/LaunchAgents/com.dynamic-wallpaper.plist
```

### Wallpaper not changing

1. Check the logs:
```bash
cat /tmp/dynamic-wallpaper.log
cat /tmp/dynamic-wallpaper.err
```

2. Verify your configuration:
```bash
dynamic-wallpaper --status
```

3. Test manually:
```bash
dynamic-wallpaper --apply
```

4. Make sure your wallpaper files exist and paths are correct

### Permissions issues

The app needs permission to set wallpapers. If prompted, allow access in System Preferences > Security & Privacy.

## Development

### Building

```bash
swift build -c release
```

### Running manually

```bash
swift run
```

### Testing

Toggle between light and dark mode in System Preferences > General > Appearance to test the automatic switching.

## License

MIT

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.
