#!/bin/bash

set -euo pipefail

LABEL="com.dynamic-wallpaper"
BIN_DIR="${DYNAMIC_WALLPAPER_BIN_DIR:-$HOME/.local/bin}"
BIN_PATH="$BIN_DIR/dynamic-wallpaper"
PLIST_PATH="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_DIR="$HOME/Library/Logs/dynamic-wallpaper"

usage() {
    cat <<EOF
Usage:
  ./install.sh
  ./install.sh --generate-plist <path>

Environment:
  DYNAMIC_WALLPAPER_BIN_DIR   Install directory for the executable (default: \$HOME/.local/bin)
EOF
}

xml_escape() {
    printf '%s' "$1" | sed \
        -e 's/&/\&amp;/g' \
        -e 's/</\&lt;/g' \
        -e 's/>/\&gt;/g' \
        -e 's/"/\&quot;/g' \
        -e "s/'/\\&apos;/g"
}

write_plist() {
    local output_path="$1"
    local escaped_bin_path escaped_stdout_path escaped_stderr_path

    escaped_bin_path="$(xml_escape "$BIN_PATH")"
    escaped_stdout_path="$(xml_escape "$LOG_DIR/stdout.log")"
    escaped_stderr_path="$(xml_escape "$LOG_DIR/stderr.log")"

    cat > "$output_path" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$LABEL</string>
    <key>ProgramArguments</key>
    <array>
        <string>$escaped_bin_path</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>$escaped_stdout_path</string>
    <key>StandardErrorPath</key>
    <string>$escaped_stderr_path</string>
</dict>
</plist>
EOF
}

if [ "${1:-}" = "--help" ] || [ "${1:-}" = "-h" ]; then
    usage
    exit 0
fi

if [ "${1:-}" = "--generate-plist" ]; then
    if [ $# -ne 2 ]; then
        usage >&2
        exit 64
    fi
    mkdir -p "$(dirname "$2")"
    write_plist "$2"
    plutil -lint "$2"
    exit 0
fi

if [ $# -ne 0 ]; then
    usage >&2
    exit 64
fi

echo "Installing Dynamic Wallpaper..."

echo "Building executable..."
swift build -c release

echo "Installing executable to $BIN_PATH..."
mkdir -p "$BIN_DIR"
cp .build/release/dynamic-wallpaper "$BIN_PATH"
chmod 755 "$BIN_PATH"

# Re-sign after copying. Some macOS versions reject SwiftPM's linker-signed
# executable from the installed location with "Taskgated Invalid Signature".
if command -v codesign >/dev/null 2>&1; then
    echo "Signing installed executable..."
    codesign --force --sign - "$BIN_PATH"
else
    echo "codesign not found; skipping ad-hoc signing" >&2
fi

echo "Preparing LaunchAgent..."
mkdir -p "$HOME/Library/LaunchAgents" "$LOG_DIR"
TEMP_PLIST="$(mktemp "${TMPDIR:-/tmp}/dynamic-wallpaper.XXXXXX.plist")"
trap 'rm -f "$TEMP_PLIST"' EXIT
write_plist "$TEMP_PLIST"
plutil -lint "$TEMP_PLIST"

echo "Reloading LaunchAgent..."
launchctl bootout "gui/$(id -u)" "$PLIST_PATH" 2>/dev/null || launchctl unload "$PLIST_PATH" 2>/dev/null || true
cp "$TEMP_PLIST" "$PLIST_PATH"
launchctl bootstrap "gui/$(id -u)" "$PLIST_PATH" 2>/dev/null || launchctl load "$PLIST_PATH"

echo ""
echo "Installation complete!"
echo ""
echo "Installed binary: $BIN_PATH"
echo "LaunchAgent:      $PLIST_PATH"
echo "Logs:             $LOG_DIR/stdout.log"
echo "                  $LOG_DIR/stderr.log"
echo ""
echo "Next steps:"
echo "1. Make sure $BIN_DIR is on your PATH if it is not already."
echo "2. Configure your wallpapers:"
echo "   dynamic-wallpaper --configure --light-wallpaper ~/path/to/light.jpg --light-option fill"
echo "   dynamic-wallpaper --configure --dark-wallpaper ~/path/to/dark.jpg --dark-option fill"
echo "3. Check status:"
echo "   dynamic-wallpaper --status"
