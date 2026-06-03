import Foundation

public final class ThemeChangeListener: NSObject {
    public override init() {
        super.init()
    }

    public func startListening() {
        print("Starting to listen for theme changes...")

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleThemeChange),
            name: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil
        )

        WallpaperManager.shared.setWallpaperForCurrentAppearance()
    }

    @objc private func handleThemeChange() {
        print("Theme changed notification received")
        WallpaperManager.shared.setWallpaperForCurrentAppearance()
    }
}
