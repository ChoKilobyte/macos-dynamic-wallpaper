# macOS Dynamic Wallpaper

A small macOS LaunchAgent that switches your desktop wallpaper when you toggle between light and dark mode.

## Features

- Listens for `AppleInterfaceThemeChangedNotification`
- Stores separate light and dark mode wallpapers
- Supports `tile`, `stretch`, `fit`, `fill`, and `center` display options
- Uses an explicit UserDefaults domain: `com.jasonwoodland.dynamic-wallpaper`
- Validates CLI input before saving configuration
- Runs as a per-user LaunchAgent
- Avoids AppleScript/System Events unless you explicitly enable the fallback

## Requirements

- macOS 11.0 or later
- Swift 5.9 or later
- Xcode Command Line Tools

## Installation

```bash
git clone https://github.com/jasonwoodland/macos-dynamic-wallpaper.git
cd macos-dynamic-wallpaper
make install
```

The installer:

- Builds the Swift executable
- Installs it to `$HOME/.local/bin/dynamic-wallpaper` by default
- Ad-hoc signs the executable in its final location
- Generates and lints a LaunchAgent plist for your actual install path
- Loads the LaunchAgent for your user session
- Writes logs to `~/Library/Logs/dynamic-wallpaper/`

If `$HOME/.local/bin` is not on your `PATH`, add it or run the executable by full path. To choose another install directory:

```bash
DYNAMIC_WALLPAPER_BIN_DIR="$HOME/bin" make install
```

## Configuration

Configure wallpapers with `--configure`. Paths must already exist, display options must be valid, and unknown flags fail with a nonzero exit.

```bash
dynamic-wallpaper --configure \
  --light-wallpaper ~/Pictures/light.jpg \
  --dark-wallpaper ~/Pictures/dark.jpg \
  --light-option fill \
  --dark-option fill
```

### Display Options

Available options for `--light-option` and `--dark-option`:

- `tile` - Tiles the image across the screen
- `stretch` - Stretches the image to fill the screen, which may distort it
- `fit` - Fits the whole image on screen, which may show borders
- `fill` - Fills the screen while maintaining aspect ratio
- `center` - Centers the image at native size

### All-desktops fallback

By default, the app uses `NSWorkspace` only. Older versions also invoked System Events AppleScript for every non-tile wallpaper change, which can trigger Automation permission prompts.

If you need the broader System Events behavior for external displays/spaces, opt in:

```bash
dynamic-wallpaper --configure --all-desktops-fallback enabled
```

Disable it again with:

```bash
dynamic-wallpaper --configure --all-desktops-fallback disabled
```

## Usage

Show current configuration:

```bash
dynamic-wallpaper --status
```

Apply the wallpaper for the current appearance immediately:

```bash
dynamic-wallpaper --apply
```

Show help:

```bash
dynamic-wallpaper --help
```

View logs:

```bash
tail -f ~/Library/Logs/dynamic-wallpaper/stdout.log
tail -f ~/Library/Logs/dynamic-wallpaper/stderr.log
```

## How It Works

1. The LaunchAgent runs `dynamic-wallpaper` at login and keeps it running.
2. The process listens for `AppleInterfaceThemeChangedNotification`.
3. On startup or notification, it reads the current appearance and configured wallpaper from `com.jasonwoodland.dynamic-wallpaper`.
4. It applies the selected wallpaper to connected screens.
5. If `--all-desktops-fallback enabled` is configured, it also asks System Events to set every desktop picture.

Existing preferences available through the old standard defaults domain or the previously documented `com.apple.dt.Xcode` domain are migrated into the explicit defaults domain when read.

## Uninstallation

```bash
make uninstall
```

This unloads the LaunchAgent, removes the user-local executable, removes a legacy `/usr/local/bin/dynamic-wallpaper` executable if present, and cleans logs/temp tiled wallpapers. The underlying `install.sh` and `uninstall.sh` scripts are still available for direct use if you prefer.

Preferences are preserved. To remove them:

```bash
defaults delete com.jasonwoodland.dynamic-wallpaper
```

## Troubleshooting

### LaunchAgent not starting

Check the service:

```bash
launchctl print gui/$(id -u)/com.dynamic-wallpaper
```

Reload it:

```bash
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.dynamic-wallpaper.plist 2>/dev/null || true
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.dynamic-wallpaper.plist
```

### Wallpaper not changing

1. Check logs in `~/Library/Logs/dynamic-wallpaper/`.
2. Verify configuration with `dynamic-wallpaper --status`.
3. Run `dynamic-wallpaper --apply`.
4. Confirm configured files exist and are readable.
5. Enable `--all-desktops-fallback enabled` only if you need System Events behavior across spaces/displays.

### Permissions prompts

`NSWorkspace` wallpaper changes normally do not need Automation access. The optional all-desktops fallback uses System Events and may prompt for Automation permission in System Settings > Privacy & Security.

## Development

The Makefile is the primary development interface:

```bash
make build      # swift build -c release
make test       # swift test
make lint       # scripts and plist checks
make ci         # build + test + lint
```

Run without installing:

```bash
swift run dynamic-wallpaper --status
```

Generate and lint a LaunchAgent plist:

```bash
make plist
# or choose the output path:
PLIST=/tmp/com.dynamic-wallpaper.plist make plist
```

Manual behavior testing still requires toggling macOS light/dark appearance or running `dynamic-wallpaper --apply`, which changes your desktop wallpaper.

## License

MIT. See [LICENSE](LICENSE).

## Contributing

Contributions are welcome. Please keep changes small, tested, and boring.
