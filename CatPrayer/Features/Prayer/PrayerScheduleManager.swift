import Foundation
import Combine

@MainActor
final class PrayerScheduleManager: ObservableObject {
    @Published private(set) var todayEntries: [PrayerEntry] = []
    @Published private(set) var snapshot: PrayerStatusSnapshot?

    private var config: PrayerCalculationConfig
    private let calendar: Calendar
    private var cachedDayKey: String = ""
    private var cachedTomorrowSubuh: Date?
    private var countdownTimer: Timer?

    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    init(
        config: PrayerCalculationConfig = .depokDefault,
        calendar: Calendar = .current
    ) {
        self.config = config
        self.calendar = calendar
        refreshScheduleIfNeeded(now: Date())
        updateSnapshot(now: Date())
        startCountdownTimer()
    }

    deinit {
        countdownTimer?.invalidate()
    }

    func updateConfig(_ newConfig: PrayerCalculationConfig) {
        config = newConfig
        cachedDayKey = ""
        refreshScheduleIfNeeded(now: Date())
        updateSnapshot(now: Date())
    }

    func refreshScheduleIfNeeded(now: Date) {
        let key = dayKey(for: now)
        guard key != cachedDayKey else { return }

        cachedDayKey = key
        let todayMap = PrayerCalculator.calculateTodaySchedule(
            for: now,
            calendar: calendar,
            config: config
        )

        todayEntries = PrayerName.allCases.compactMap { name in
            guard let date = todayMap[name] else { return nil }
            return PrayerEntry(name: name, date: date, isTomorrow: false)
        }

        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) {
            let tomorrowMap = PrayerCalculator.calculateTodaySchedule(
                for: tomorrow,
                calendar: calendar,
                config: config
            )
            cachedTomorrowSubuh = tomorrowMap[.subuh]
        }
    }

    func updateSnapshot(now: Date = Date()) {
        refreshScheduleIfNeeded(now: now)
        guard !todayEntries.isEmpty else { return }

        // Cari sholat berikutnya hari ini
        var nextEntry: PrayerEntry?
        var previousEntry: PrayerEntry?

        for entry in todayEntries {
            if entry.date > now {
                nextEntry = entry
                break
            } else {
                previousEntry = entry
            }
        }

        // Jika sudah lewat Isya hari ini, sholat berikutnya adalah Subuh besok,
        // dan sholat sebelumnya adalah Isya hari ini.
        if nextEntry == nil {
            previousEntry = todayEntries.last
            if let tomorrowSubuh = cachedTomorrowSubuh {
                nextEntry = PrayerEntry(name: .subuh, date: tomorrowSubuh, isTomorrow: true)
            } else if let first = todayEntries.first,
                      let fallbackDate = calendar.date(byAdding: .day, value: 1, to: first.date) {
                nextEntry = PrayerEntry(name: .subuh, date: fallbackDate, isTomorrow: true)
            }
        }

        guard let resolvedNext = nextEntry else { return }

        let remaining = max(0, Int(resolvedNext.date.timeIntervalSince(now)))
        snapshot = PrayerStatusSnapshot(
            previousPrayer: previousEntry,
            nextPrayer: resolvedNext,
            remainingSeconds: remaining,
            formattedTimeRemaining: Self.formatDuration(seconds: remaining),
            formattedNextPrayerTime: Self.clockFormatter.string(from: resolvedNext.date),
            formattedPreviousPrayerTime: previousEntry.map { Self.clockFormatter.string(from: $0.date) }
        )
    }

    private func startCountdownTimer() {
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.updateSnapshot(now: Date())
            }
        }
        if let countdownTimer {
            RunLoop.main.add(countdownTimer, forMode: .common)
        }
    }

    private func dayKey(for date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    static func formatDuration(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let hours = clamped / 3600
        let minutes = (clamped % 3600) / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }
}
