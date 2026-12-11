import Combine
import CoreGraphics
import Foundation

@MainActor
final class CatViewModel: ObservableObject {

    @Published private(set) var location: CatLocation = .dock {
        didSet {
            onLocationChange?(location)
            if !showPrayerBubble {
                updateBehaviorForLocation()
            }
        }
    }

    @Published private(set) var animState: CatAnimState = .idle
    @Published private(set) var isFacingLeft: Bool = false

    @Published var showPrayerBubble: Bool = false
    @Published var prayerBubbleSide: BubbleHorizontalSide = .trailing
    let prayerManager = PrayerScheduleManager(config: .depokDefault)

    var onLocationChange: ((CatLocation) -> Void)?
    var onRunRequested: (() -> Void)?
    var onStopMovingRequested: (() -> Void)?
    var onBubbleVisibilityChange: ((Bool) -> Void)?

    private var behaviorTimer: Timer?
    private var resetTask: Task<Void, Never>?
    private var bubbleSequenceTask: Task<Void, Never>?

    @Published private(set) var character: PetCharacter = .cat

    init() {
        startAutonomousBehavior()
    }

    func setFullscreen(_ fullscreen: Bool) {
        let newLocation: CatLocation = fullscreen ? .fullscreen : .dock
        guard location != newLocation else { return }
        location = newLocation
    }

    func setFacingDirection(deltaX: CGFloat) {
        guard abs(deltaX) > 0.5 else { return }
        isFacingLeft = deltaX < 0
    }

    func onCatTapped() {
        resetTask?.cancel()
        bubbleSequenceTask?.cancel()
        behaviorTimer?.invalidate()

        // 1. Berhentikan kucing & diam di tempat selama baca jadwal sholat
        onStopMovingRequested?()
        animState = .idle
        setPrayerBubbleVisible(true)

        // 2. Setelah 6 detik, tutup bubble baru kucing mulai lari/jalan
        bubbleSequenceTask = Task {
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }

            setPrayerBubbleVisible(false)
            animState = .run
            onRunRequested?()
            startAutonomousBehavior()

            resetTask = Task {
                try? await Task.sleep(for: .seconds(CatTuningConfig.maxRunFallbackSeconds))
                guard !Task.isCancelled else { return }
                updateBehaviorForLocation()
            }
        }
    }

    func updateBubbleSide(forCatMidX catMidX: CGFloat, screenFrame: CGRect) {
        let preferredSide: BubbleHorizontalSide = catMidX > screenFrame.midX ? .leading : .trailing
        if prayerBubbleSide != preferredSide {
            prayerBubbleSide = preferredSide
        }
    }

    private func setPrayerBubbleVisible(_ visible: Bool) {
        guard showPrayerBubble != visible else { return }
        showPrayerBubble = visible
        onBubbleVisibilityChange?(visible)
    }

    @MainActor
    private func startAutonomousBehavior() {
        behaviorTimer?.invalidate()
        behaviorTimer = Timer.scheduledTimer(
            withTimeInterval: CatTuningConfig.autonomousBehaviorInterval,
            repeats: true
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.pickRandomBehavior()
            }
        }
    }

    private func updateBehaviorForLocation() {
        switch location {
        case .fullscreen:
            animState = [.idle, .happy].randomElement() ?? .idle
        case .dock:
            animState = [.idle, .walk, .happy].randomElement() ?? .idle
        }
    }

    private func pickRandomBehavior() {
        guard !showPrayerBubble else { return }

        if Bool.random() {
            isFacingLeft.toggle()
        }

        switch location {
        case .fullscreen:
            animState = [.idle, .happy].randomElement() ?? .idle
        case .dock:
            animState = [.idle, .walk, .run, .happy].randomElement() ?? .idle
        }
    }

    func selectCharacter(_ newCharacter: PetCharacter) {
        guard character != newCharacter else { return }
        character = newCharacter
    }

    func finishMoving() {
        resetTask?.cancel()
        updateBehaviorForLocation()
    }

    deinit {
        behaviorTimer?.invalidate()
        resetTask?.cancel()
        bubbleSequenceTask?.cancel()
    }
}
