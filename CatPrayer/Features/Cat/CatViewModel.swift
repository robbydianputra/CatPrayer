import Combine
import Foundation

@MainActor
final class CatViewModel: ObservableObject {

    @Published private(set) var location: CatLocation = .dock {
        didSet {
            onLocationChange?(location)
            updateBehaviorForLocation()
        }
    }

    @Published private(set) var animState: CatAnimState = .idle
    @Published private(set) var isFacingLeft: Bool = false

    var onLocationChange: ((CatLocation) -> Void)?
    var onRunRequested: (() -> Void)?

    private var behaviorTimer: Timer?
    private var resetTask: Task<Void, Never>?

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
        animState = .run
        onRunRequested?()

        // Fallback safety kalau timer batal
        resetTask = Task {
            try? await Task.sleep(for: .seconds(CatTuningConfig.maxRunFallbackSeconds))
            guard !Task.isCancelled else { return }
            updateBehaviorForLocation()
        }
    }

    private func startAutonomousBehavior() {
        behaviorTimer = Timer.scheduledTimer(
            withTimeInterval: CatTuningConfig.autonomousBehaviorInterval,
            repeats: true
        ) { [weak self] _ in
            Task { @MainActor in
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
    
    func finishMoving() {
        resetTask?.cancel()
        updateBehaviorForLocation()
    }

    deinit {
        behaviorTimer?.invalidate()
        resetTask?.cancel()
    }
}
