import Foundation

enum PetCharacter: String, CaseIterable, Identifiable {
    case cat
    case rabbit
    case bear

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cat:    return "Cat"
        case .rabbit: return "Rabbit"
        case .bear:   return "Bear"
        }
    }

    var assetName: String {
        switch self {
        case .cat:    return "cat_spritesheet"
        case .rabbit: return "rabbit_spritesheet"
        case .bear:   return "bear_spritesheet"
        }
    }
}
