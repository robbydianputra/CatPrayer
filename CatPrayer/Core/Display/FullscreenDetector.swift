import AppKit
import ApplicationServices
import CoreGraphics

final class FullscreenDetector {

    func isFullscreen(screen: NSScreen) -> Bool {
        guard let frontmostApp = NSWorkspace.shared.frontmostApplication else {
            return false
        }

        // Abaikan jika aplikasi overlay sendiri yang sedang aktif
        if frontmostApp.processIdentifier == ProcessInfo.processInfo.processIdentifier {
            return false
        }

        // Paksa ke mode .fullscreen setiap kali Google Chrome aktif
        if frontmostApp.bundleIdentifier == "com.google.Chrome"
            || frontmostApp.localizedName?.localizedCaseInsensitiveContains("chrome") == true
        {
            return true
        }

        // 1. Cek via Accessibility API (AXFullScreen) untuk app lain (Xcode, Android Studio, Safari, dll.)
        if isAXFullscreen(pid: frontmostApp.processIdentifier) {
            return true
        }

        // 2. Fallback via ukuran window
        return isWindowCoveringScreen(
            pid: Int(frontmostApp.processIdentifier),
            preferredScreen: screen
        )
    }

    private func isAXFullscreen(pid: pid_t) -> Bool {
        let appElement = AXUIElementCreateApplication(pid)

        var focusedWindowValue: CFTypeRef?
        let windowResult = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedWindowAttribute as CFString,
            &focusedWindowValue
        )

        guard windowResult == .success, let windowElement = focusedWindowValue else {
            return false
        }

        var fullscreenValue: CFTypeRef?
        let fsResult = AXUIElementCopyAttributeValue(
            windowElement as! AXUIElement,
            "AXFullScreen" as CFString,
            &fullscreenValue
        )

        if fsResult == .success, let isFull = fullscreenValue as? Bool {
            return isFull
        }

        return false
    }

    private func isWindowCoveringScreen(pid: Int, preferredScreen: NSScreen) -> Bool {
        guard
            let primaryScreen = NSScreen.screens.first,
            let windows = CGWindowListCopyWindowInfo([.excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else {
            return false
        }

        let primaryHeight = primaryScreen.frame.height
        let screensToCheck = [preferredScreen] + NSScreen.screens.filter { $0 != preferredScreen }

        for window in windows {
            guard
                let ownerPID = window[kCGWindowOwnerPID as String] as? Int,
                ownerPID == pid,
                let boundsDictionary = window[kCGWindowBounds as String] as? NSDictionary,
                let cgBounds = CGRect(dictionaryRepresentation: boundsDictionary)
            else {
                continue
            }

            let alpha = window[kCGWindowAlpha as String] as? Double ?? 1.0
            if alpha <= 0.01 { continue }

            let layer = window[kCGWindowLayer as String] as? Int ?? -1
            guard layer == 0 else { continue }

            let appKitRect = CGRect(
                x: cgBounds.origin.x,
                y: primaryHeight - (cgBounds.origin.y + cgBounds.height),
                width: cgBounds.width,
                height: cgBounds.height
            )

            for candidate in screensToCheck {
                let wideEnough = appKitRect.width >= candidate.frame.width - 25
                let tallEnough =
                    appKitRect.height >= candidate.frame.height - 45 ||
                    appKitRect.height >= candidate.visibleFrame.height + 15

                let horizontalOverlap =
                    abs(appKitRect.midX - candidate.frame.midX) <= candidate.frame.width * 0.75

                if wideEnough && tallEnough && horizontalOverlap {
                    return true
                }
            }
        }

        return false
    }
}
