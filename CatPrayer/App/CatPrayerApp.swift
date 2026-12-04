import AppKit
import SwiftUI

@main
struct CatPrayerApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self)
    var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private let overlayManager = CatOverlayManager()
    private let fullscreenDetector = FullscreenDetector()
    private let catViewModel = CatViewModel()

    private var fullscreenTimer: Timer?
    private var spaceObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(
        _ notification: Notification
    ) {
        overlayManager.show(viewModel: catViewModel)

        setupSpaceObserver()
        startFullscreenDetection()
        evaluateFullscreenState()
    }

    private func setupSpaceObserver() {
        spaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.evaluateFullscreenState()
            }
        }
    }

    private func startFullscreenDetection() {
        fullscreenTimer = Timer.scheduledTimer(
            withTimeInterval: 1.0,
            repeats: true
        ) { [weak self] _ in
            Task { @MainActor in
                self?.evaluateFullscreenState()
            }
        }
    }

    private func evaluateFullscreenState() {
        let screen = NSScreen.main ?? NSScreen.screens.first
            guard let screen else {
                return
            }

            let fullscreen = fullscreenDetector.isFullscreen(screen: screen)
            catViewModel.setFullscreen(fullscreen)
    }

    func applicationWillTerminate(
        _ notification: Notification
    ) {
        fullscreenTimer?.invalidate()
        if let spaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(spaceObserver)
        }
        overlayManager.close()
    }
}
