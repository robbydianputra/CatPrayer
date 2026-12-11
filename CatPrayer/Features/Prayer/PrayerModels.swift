import Foundation

enum PrayerName: String, CaseIterable, Sendable {
    case subuh = "Subuh"
    case dzuhur = "Dzuhur"
    case ashar = "Ashar"
    case maghrib = "Maghrib"
    case isya = "Isya"
}

struct PrayerEntry: Identifiable, Equatable, Sendable {
    let id: String
    let name: PrayerName
    let date: Date
    let isTomorrow: Bool

    init(name: PrayerName, date: Date, isTomorrow: Bool = false) {
        self.id = "\(name.rawValue)-\(isTomorrow ? "tomorrow" : "today")"
        self.name = name
        self.date = date
        self.isTomorrow = isTomorrow
    }
}

struct PrayerStatusSnapshot: Equatable, Sendable {
    let previousPrayer: PrayerEntry?
    let nextPrayer: PrayerEntry
    let remainingSeconds: Int
    let formattedTimeRemaining: String
    let formattedNextPrayerTime: String
    let formattedPreviousPrayerTime: String?

    var isApproachingNextPrayer: Bool {
        remainingSeconds > 0 && remainingSeconds <= 20 * 60
    }
}
