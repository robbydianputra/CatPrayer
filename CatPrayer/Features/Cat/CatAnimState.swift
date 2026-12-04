import Foundation

enum CatAnimState: String, CaseIterable {
    case idle
    case walk
    case run
    case happy
    case jump

    var fps: Double {
        switch self {
        case .idle:  return CatTuningConfig.idleFPS
        case .happy: return CatTuningConfig.happyFPS
        case .walk:  return CatTuningConfig.walkFPS
        case .run:   return CatTuningConfig.runFPS
        case .jump:  return CatTuningConfig.jumpFPS
        }
    }
}
