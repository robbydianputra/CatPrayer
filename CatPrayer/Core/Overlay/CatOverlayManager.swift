import AppKit
import SwiftUI

@MainActor
final class CatOverlayManager {

    private var panel: NSPanel?
    private let positionManager = CatPositionManager()
    private var viewModel: CatViewModel?
    private var moveTimer: Timer?
    private var targetX: CGFloat?
    private var rightClickMonitor: Any?

    func show(viewModel: CatViewModel) {
        self.viewModel = viewModel
        
        setupRightClickMenu()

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

        bindViewModel()
    }

    func move(to location: CatLocation) {
        guard let panel else { return }

        let screen = resolveScreen()
        let desiredFrame = positionManager.frame(
            for: location,
            screen: screen
        )

        // Pertahankan targetX lari jika sedang berjalan, cukup sesuaikan origin.y
        var newFrame = desiredFrame
        if let activeGoalX = targetX, moveTimer != nil {
            newFrame.origin.x = activeGoalX
        }

        #if DEBUG
        print(
            "[CatOverlay] location=\(location) | visibleMinY=\(screen.visibleFrame.minY) | frameMinY=\(screen.frame.minY) | newFrame=\(newFrame)"
        )
        #endif

        NSAnimationContext.runAnimationGroup { context in
            context.duration = CatTuningConfig.locationTransitionDuration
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
        moveTimer?.invalidate()
        moveTimer = nil
        targetX = nil
        panel?.close()
        panel = nil
        viewModel = nil
    }

    private func resolveScreen() -> NSScreen {
        panel?.screen ?? NSScreen.main ?? NSScreen.screens.first!
    }

    private func bindViewModel() {
        viewModel?.onLocationChange = { [weak self] location in
            Task { @MainActor in
                self?.move(to: location)
            }
        }

        viewModel?.onRunRequested = { [weak self] in
            Task { @MainActor in
                self?.runToRandomPosition()
            }
        }
    }
    
    @MainActor
    private func startMoving(to newTargetX: CGFloat, speedPointsPerSecond: CGFloat) {
        moveTimer?.invalidate()
        targetX = newTargetX

        guard let panel, let viewModel else { return }
        let deltaX = newTargetX - panel.frame.origin.x
        viewModel.setFacingDirection(deltaX: deltaX)

        let interval: TimeInterval = 1.0 / CatTuningConfig.moveTickFPS
        let stepDistance = speedPointsPerSecond * interval

        moveTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard
                    let self,
                    let panel = self.panel,
                    let goalX = self.targetX
                else {
                    timer.invalidate()
                    return
                }

                let currentX = panel.frame.origin.x
                let remaining = goalX - currentX

                if abs(remaining) <= stepDistance {
                    var finalFrame = panel.frame
                    finalFrame.origin.x = goalX
                    panel.setFrame(finalFrame, display: true)
                    self.targetX = nil
                    timer.invalidate()
                    self.viewModel?.finishMoving()
                    return
                }

                let direction: CGFloat = remaining >= 0 ? 1 : -1
                var nextFrame = panel.frame
                nextFrame.origin.x = currentX + (direction * stepDistance)
                panel.setFrame(nextFrame, display: true)
            }
        }
    }
    
    func runToRandomPosition() {
        guard let panel else { return }
    
        let screen = resolveScreen()
        let usableRect = screen.visibleFrame
        
        let margin = CatTuningConfig.horizontalMargin
        let minX = usableRect.minX + margin
        let maxX = max(minX + 10, usableRect.maxX - panel.frame.width - margin)

        let currentX = panel.frame.origin.x
        var chosenX = CGFloat.random(in: minX...maxX)

        if abs(chosenX - currentX) < CatTuningConfig.minRunDistance {
            let step = CatTuningConfig.fallbackRunStep
            chosenX = (currentX + step <= maxX)
                ? currentX + step
                : max(minX, currentX - step)
        }

        startMoving(
            to: chosenX,
            speedPointsPerSecond: CatTuningConfig.runSpeedPointsPerSecond
        )
    }
    
    private func setupRightClickMenu() {
        if let rightClickMonitor {
            NSEvent.removeMonitor(rightClickMonitor)
            self.rightClickMonitor = nil
        }

        rightClickMonitor = NSEvent.addLocalMonitorForEvents(matching: .rightMouseDown) { [weak self] event in
            guard let self, let panel = self.panel, panel.isVisible else {
                return event
            }

            let screenLocation = NSEvent.mouseLocation
            if panel.frame.contains(screenLocation) {
                self.showContextMenu(at: screenLocation, for: event)
                return nil
            }

            return event
        }
    }

    private func showContextMenu(at screenLocation: CGPoint, for event: NSEvent) {
        let menu = NSMenu(title: "Cat Menu")

        // Submenu Change Character
        let changeCharMenu = NSMenu(title: "Change Character")
        let currentCharacter = viewModel?.character ?? .cat

        for pet in PetCharacter.allCases {
            let item = NSMenuItem(
                title: pet.title,
                action: #selector(didSelectCharacter(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = pet
            item.state = (pet == currentCharacter) ? .on : .off
            changeCharMenu.addItem(item)
        }

        let changeCharItem = NSMenuItem(
            title: "Change Character",
            action: nil,
            keyEquivalent: ""
        )
        changeCharItem.submenu = changeCharMenu
        menu.addItem(changeCharItem)

        menu.addItem(.separator())

        let exitItem = NSMenuItem(
            title: "Exit",
            action: #selector(exitApp),
            keyEquivalent: ""
        )
        exitItem.target = self
        menu.addItem(exitItem)

        if let panel, let contentView = panel.contentView {
            let windowPoint = panel.convertPoint(fromScreen: screenLocation)
            let localPoint = contentView.convert(windowPoint, from: nil)
            menu.popUp(positioning: nil, at: localPoint, in: contentView)
        } else {
            menu.popUp(positioning: nil, at: screenLocation, in: nil)
        }
    }

    @objc private func didSelectCharacter(_ sender: NSMenuItem) {
        guard let pet = sender.representedObject as? PetCharacter else { return }
        viewModel?.selectCharacter(pet)
    }

    @objc private func exitApp() {
        close()
        NSApplication.shared.terminate(nil)
    }
}
