import AppKit
import SwiftUI

@MainActor
final class CatOverlayManager {

    private var panel: NSPanel?
    private let positionManager = CatPositionManager()

    func show(viewModel: CatViewModel) {
        let initialScreen = resolveScreen()
        let initialFrame = positionManager.frame(
            for: .dock,
            screen: initialScreen
        )

        let panel = NSPanel(
            contentRect: initialFrame,
            styleMask: [
                .borderless,
                .nonactivatingPanel
            ],
            backing: .buffered,
            defer: false
        )

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating

        // Hapus .stationary agar panel tidak terkunci saat pindah Space / fullscreen
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary
        ]

        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isMovableByWindowBackground = false

        panel.contentView = NSHostingView(
            rootView: CatView(viewModel: viewModel)
        )

        panel.orderFrontRegardless()
        self.panel = panel

        viewModel.onLocationChange = { [weak self] location in
            Task { @MainActor in
                self?.move(to: location)
            }
        }
    }

    func move(to location: CatLocation) {
        guard let panel else { return }

        let screen = resolveScreen()
        let newFrame = positionManager.frame(
            for: location,
            screen: screen
        )

        #if DEBUG
        print(
            "[CatOverlay] location=\(location) | visibleMinY=\(screen.visibleFrame.minY) | frameMinY=\(screen.frame.minY) | newFrame=\(newFrame)"
        )
        #endif

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.7
            context.timingFunction = CAMediaTimingFunction(
                name: .easeInEaseOut
            )

            panel.animator().setFrame(
                newFrame,
                display: true
            )
        }
    }

    func close() {
        panel?.close()
        panel = nil
    }

    private func resolveScreen() -> NSScreen {
        panel?.screen ?? NSScreen.main ?? NSScreen.screens.first!
    }
}
