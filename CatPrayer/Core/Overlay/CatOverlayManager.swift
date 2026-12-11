import AppKit
import SwiftUI

@MainActor
final class CatOverlayManager {

    private var panel: NSPanel?
    private let positionManager = CatPositionManager()
    private var viewModel: CatViewModel?
    private var moveTimer: Timer?
    private var targetCatX: CGFloat?
    private var rightClickMonitor: Any?

    // Lebar & tinggi ekstra untuk menampung PrayerThoughtBubbleView di kiri/kanan atas kucing
    private let bubbleExtraSideWidth: CGFloat = 85
    private let bubbleExtraTopHeight: CGFloat = 98

    func show(viewModel: CatViewModel) {
        self.viewModel = viewModel

        setupRightClickMenu()

        let initialScreen = resolveScreen()
        let baseFrame = positionManager.frame(for: .dock, screen: initialScreen)
        let initialFrame = makePanelFrame(
            catX: baseFrame.origin.x,
            location: .dock,
            screen: initialScreen,
            isBubbleVisible: false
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
        let isBubbleVisible = viewModel?.showPrayerBubble == true
        let activeCatX = targetCatX ?? currentCatX(in: panel, isBubbleVisible: isBubbleVisible)

        let newFrame = makePanelFrame(
            catX: activeCatX,
            location: location,
            screen: screen,
            isBubbleVisible: isBubbleVisible
        )

        NSAnimationContext.runAnimationGroup { context in
            context.duration = CatTuningConfig.locationTransitionDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            panel.animator().setFrame(newFrame, display: true)
        }
    }

    func close() {
        moveTimer?.invalidate()
        moveTimer = nil
        targetCatX = nil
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

        viewModel?.onStopMovingRequested = { [weak self] in
            Task { @MainActor in
                self?.stopMoving()
            }
        }

        viewModel?.onBubbleVisibilityChange = { [weak self] isVisible in
            Task { @MainActor in
                self?.syncPanelForBubble(isVisible: isVisible)
            }
        }
    }

    private func currentCatX(in panel: NSPanel, isBubbleVisible: Bool) -> CGFloat {
        // Kucing selalu berada di tengah horizontal panel (simetris kiri-kanan)
        let extraSide = isBubbleVisible ? bubbleExtraSideWidth : 0
        return panel.frame.origin.x + extraSide
    }

    private func makePanelFrame(
        catX: CGFloat,
        location: CatLocation,
        screen: NSScreen,
        isBubbleVisible: Bool
    ) -> NSRect {
        let baseSize = CatTuningConfig.panelSize
        let baseFrame = positionManager.frame(for: location, screen: screen)
        let usable = screen.visibleFrame
        let margin = CatTuningConfig.horizontalMargin

        // Clamp posisi fisik kucing agar selalu di dalam area aman layar
        let minCatX = usable.minX + margin
        let maxCatX = max(minCatX, usable.maxX - baseSize.width - margin)
        let clampedCatX = min(max(catX, minCatX), maxCatX)

        // Update arah bubble (kiri/kanan) berdasarkan posisi kucing di layar
        viewModel?.updateBubbleSide(
            forCatMidX: clampedCatX + baseSize.width / 2,
            screenFrame: usable
        )

        let extraSide = isBubbleVisible ? bubbleExtraSideWidth : 0
        let extraTop = isBubbleVisible ? bubbleExtraTopHeight : 0

        return NSRect(
            x: clampedCatX - extraSide,
            y: baseFrame.origin.y,
            width: baseSize.width + (extraSide * 2),
            height: baseSize.height + extraTop
        )
    }

    private func syncPanelForBubble(isVisible: Bool) {
        guard let panel, let viewModel else { return }

        let screen = resolveScreen()
        // Sebelum berubah, ambil catX dari state panel sebelumnya
        let wasVisible = !isVisible
        let catX = currentCatX(in: panel, isBubbleVisible: wasVisible)

        let updatedFrame = makePanelFrame(
            catX: catX,
            location: viewModel.location,
            screen: screen,
            isBubbleVisible: isVisible
        )

        // Pakai origin.y panel saat ini kalau sedang dalam transisi/lari agar tidak melompat
        var finalFrame = updatedFrame
        if moveTimer != nil {
            finalFrame.origin.y = panel.frame.origin.y
        }

        panel.setFrame(finalFrame, display: true)
    }

    @MainActor
    private func startMoving(to newTargetCatX: CGFloat, speedPointsPerSecond: CGFloat) {
        moveTimer?.invalidate()
        targetCatX = newTargetCatX

        guard let panel, let viewModel else { return }
        let startCatX = currentCatX(in: panel, isBubbleVisible: viewModel.showPrayerBubble)
        viewModel.setFacingDirection(deltaX: newTargetCatX - startCatX)

        let interval: TimeInterval = 1.0 / CatTuningConfig.moveTickFPS
        let stepDistance = speedPointsPerSecond * interval

        moveTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard
                    let self,
                    let panel = self.panel,
                    let vm = self.viewModel,
                    let goalCatX = self.targetCatX
                else {
                    timer.invalidate()
                    return
                }

                let screen = self.resolveScreen()
                let isBubbleVisible = vm.showPrayerBubble
                let nowCatX = self.currentCatX(in: panel, isBubbleVisible: isBubbleVisible)
                let remaining = goalCatX - nowCatX

                if abs(remaining) <= stepDistance {
                    let finalFrame = self.makePanelFrame(
                        catX: goalCatX,
                        location: vm.location,
                        screen: screen,
                        isBubbleVisible: isBubbleVisible
                    )
                    panel.setFrame(finalFrame, display: true)
                    self.targetCatX = nil
                    timer.invalidate()
                    vm.finishMoving()
                    return
                }

                let direction: CGFloat = remaining >= 0 ? 1 : -1
                let nextCatX = nowCatX + (direction * stepDistance)
                let nextFrame = self.makePanelFrame(
                    catX: nextCatX,
                    location: vm.location,
                    screen: screen,
                    isBubbleVisible: isBubbleVisible
                )
                panel.setFrame(nextFrame, display: true)
            }
        }
    }

    func runToRandomPosition() {
        guard let panel, let viewModel else { return }

        let screen = resolveScreen()
        let usableRect = screen.visibleFrame
        let baseWidth = CatTuningConfig.panelSize.width

        let margin = CatTuningConfig.horizontalMargin
        let minCatX = usableRect.minX + margin
        let maxCatX = max(minCatX + 10, usableRect.maxX - baseWidth - margin)

        let nowCatX = currentCatX(in: panel, isBubbleVisible: viewModel.showPrayerBubble)
        var chosenCatX = CGFloat.random(in: minCatX...maxCatX)

        if abs(chosenCatX - nowCatX) < CatTuningConfig.minRunDistance {
            let step = CatTuningConfig.fallbackRunStep
            chosenCatX = (nowCatX + step <= maxCatX)
                ? nowCatX + step
                : max(minCatX, nowCatX - step)
        }

        startMoving(
            to: chosenCatX,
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

    func stopMoving() {
        moveTimer?.invalidate()
        moveTimer = nil
        targetCatX = nil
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
