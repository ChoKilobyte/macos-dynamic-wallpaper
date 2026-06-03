public let usageText = """
Usage:
  dynamic-wallpaper                    Start listening for theme changes
  dynamic-wallpaper --configure        Configure wallpaper settings
  dynamic-wallpaper --status           Show current configuration
  dynamic-wallpaper --apply            Apply wallpaper for current theme
  dynamic-wallpaper --help             Show this help

Configuration:
  --light-wallpaper <path>             Set light mode wallpaper path
  --dark-wallpaper <path>              Set dark mode wallpaper path
  --light-option <option>              Set light mode display option (tile/stretch/fit/fill/center)
  --dark-option <option>               Set dark mode display option (tile/stretch/fit/fill/center)
  --all-desktops-fallback <value>      Enable/disable System Events fallback (enabled/disabled)

Examples:
  dynamic-wallpaper --configure --light-wallpaper ~/Pictures/light.jpg --light-option fill
  dynamic-wallpaper --configure --dark-wallpaper ~/Pictures/dark.jpg --dark-option fill
  dynamic-wallpaper --configure --all-desktops-fallback enabled
"""
