import Foundation

public final class ThemeChangeListener: NSObject {
    private var timer: Timer?
    private var lastAppliedContext: WallpaperContext?

    public override init() {
        super.init()
    }

    public func startListening() {
        print("Starting to listen for appearance and focus changes...")

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleThemeChange),
            name: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil
        )

        applyIfNeeded(force: true)

        // Scheduled light/dark appearance switches (System Settings > Appearance > Auto)
        // and Focus changes do not reliably post appearance notifications, so poll both.
        let pollingTimer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            self?.applyIfNeeded()
        }
        RunLoop.main.add(pollingTimer, forMode: .common)
        timer = pollingTimer
    }

    @objc private func handleThemeChange() {
        print("Theme changed notification received")
        applyIfNeeded(force: true)
    }

    private func applyIfNeeded(force: Bool = false) {
        let manager = WallpaperManager.shared
        let context = manager.currentWallpaperContext()
        if !force, let last = lastAppliedContext, last == context {
            return
        }
        lastAppliedContext = context
        print("Wallpaper context changed: appearance=\(context.isDark ? "Dark" : "Light"), focus=\(context.focusStatus.description)")
        manager.setWallpaper(for: context)
    }
}
