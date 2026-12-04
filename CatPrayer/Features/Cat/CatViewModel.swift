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

    private var behaviorTimer: Timer?

    init() {
        startAutonomousBehavior()
    }

    func setFullscreen(_ fullscreen: Bool) {
        let newLocation: CatLocation = fullscreen ? .fullscreen : .dock
        guard location != newLocation else { return }
        location = newLocation
    }

    func onCatTapped() {
        animState = Bool.random() ? .jump : .happy

        Task {
            try? await Task.sleep(for: .seconds(1.2))
            updateBehaviorForLocation()
        }
    }

    private func startAutonomousBehavior() {
        behaviorTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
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

    deinit {
        behaviorTimer?.invalidate()
    }
}
