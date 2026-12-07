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
        animState = .run
        onRunRequested?()

        // Fallback safety kalau timer batal
        resetTask = Task {
            try? await Task.sleep(for: .seconds(CatTuningConfig.maxRunFallbackSeconds))
            guard !Task.isCancelled else { return }
            updateBehaviorForLocation()
        }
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
    }
}
