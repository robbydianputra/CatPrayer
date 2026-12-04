import Combine
import Foundation

@MainActor
final class CatViewModel: ObservableObject {

    @Published private(set) var location: CatLocation = .dock {
        didSet {
            onLocationChange?(location)
        }
    }

    var onLocationChange: ((CatLocation) -> Void)?

    func setFullscreen(_ fullscreen: Bool) {
        let newLocation: CatLocation = fullscreen
            ? .fullscreen
            : .dock

        guard location != newLocation else { return }

        location = newLocation
    }
}
