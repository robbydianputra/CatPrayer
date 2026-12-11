import Foundation

struct PrayerCalculationConfig: Equatable, Sendable {
    var latitude: Double
    var longitude: Double
    var timezoneOffsetHours: Double
    var fajrAngle: Double = 20.0      // Kemenag / MWL-ish fajr depression
    var ishaAngle: Double = 18.0      // Kemenag / MWL-ish isha depression
    var maghribMarginMinutes: Double = 2.0
    var asharShadowFactor: Double = 1.0 // Shafi'i / standar Indonesia = 1.0

    // Default sekitar Depok / Jabodetabek (WIB = UTC+7)
    static let depokDefault = PrayerCalculationConfig(
        latitude: -6.4025,
        longitude: 106.7942,
        timezoneOffsetHours: 7.0
    )
}

enum PrayerCalculator {
    static func calculateTodaySchedule(
        for date: Date,
        calendar: Calendar = .current,
        config: PrayerCalculationConfig
    ) -> [PrayerName: Date] {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1

        let jd = julianDay(year: year, month: month, day: day)
        let d = jd - 2451545.0 - (config.longitude / (15.0 * 24.0))

        let (eqOfTimeHours, declinationDeg) = sunPosition(daysSinceJ2000: d)

        // Transit (Dzuhur) dalam jam lokal
        let dhuhrHour = 12.0 + config.timezoneOffsetHours - (config.longitude / 15.0) - eqOfTimeHours

        // Subuh (sebelum Dzuhur)
        let fajrHA = hourAngle(
            elevationDeg: -config.fajrAngle,
            latitudeDeg: config.latitude,
            declinationDeg: declinationDeg
        )
        let fajrHour = dhuhrHour - (fajrHA / 15.0)

        // Ashar (setelah Dzuhur)
        let asharElevationDeg = asharElevationAngle(
            shadowFactor: config.asharShadowFactor,
            latitudeDeg: config.latitude,
            declinationDeg: declinationDeg
        )
        let asharHA = hourAngle(
            elevationDeg: asharElevationDeg,
            latitudeDeg: config.latitude,
            declinationDeg: declinationDeg
        )
        let asharHour = dhuhrHour + (asharHA / 15.0)

        // Maghrib (matahari terbenam + margin pengaman)
        let sunsetHA = hourAngle(
            elevationDeg: -0.833,
            latitudeDeg: config.latitude,
            declinationDeg: declinationDeg
        )
        let maghribHour = dhuhrHour + (sunsetHA / 15.0) + (config.maghribMarginMinutes / 60.0)

        // Isya (setelah Maghrib/senja)
        let ishaHA = hourAngle(
            elevationDeg: -config.ishaAngle,
            latitudeDeg: config.latitude,
            declinationDeg: declinationDeg
        )
        let ishaHour = dhuhrHour + (ishaHA / 15.0)

        var result: [PrayerName: Date] = [:]
        if let t = makeDate(year: year, month: month, day: day, hourFloat: fajrHour, calendar: calendar) {
            result[.subuh] = t
        }
        if let t = makeDate(year: year, month: month, day: day, hourFloat: dhuhrHour, calendar: calendar) {
            result[.dzuhur] = t
        }
        if let t = makeDate(year: year, month: month, day: day, hourFloat: asharHour, calendar: calendar) {
            result[.ashar] = t
        }
        if let t = makeDate(year: year, month: month, day: day, hourFloat: maghribHour, calendar: calendar) {
            result[.maghrib] = t
        }
        if let t = makeDate(year: year, month: month, day: day, hourFloat: ishaHour, calendar: calendar) {
            result[.isya] = t
        }
        return result
    }

    private static func julianDay(year: Int, month: Int, day: Int) -> Double {
        var y = Double(year)
        var m = Double(month)
        let d = Double(day)
        if m <= 2 {
            y -= 1
            m += 12
        }
        let a = floor(y / 100.0)
        let b = 2.0 - a + floor(a / 4.0)
        return floor(365.25 * (y + 4716.0)) + floor(30.6001 * (m + 1.0)) + d + b - 1524.5
    }

    private static func sunPosition(daysSinceJ2000 d: Double) -> (eqOfTimeHours: Double, declinationDeg: Double) {
        let gDeg = normalizeDeg(357.529 + 0.98560028 * d)
        let qDeg = normalizeDeg(280.459 + 0.98564736 * d)
        let gRad = gDeg * .pi / 180.0

        let lDeg = normalizeDeg(
            qDeg + 1.915 * sin(gRad) + 0.020 * sin(2.0 * gRad)
        )
        let lRad = lDeg * .pi / 180.0

        let obliquityDeg = 23.439 - 0.00000036 * d
        let obliquityRad = obliquityDeg * .pi / 180.0

        let sinDec = sin(obliquityRad) * sin(lRad)
        let declinationRad = asin(max(-1.0, min(1.0, sinDec)))
        let declinationDeg = declinationRad * 180.0 / .pi

        let y = tan(obliquityRad / 2.0)
        let y2 = y * y
        let l0Rad = qDeg * .pi / 180.0

        let eqTimeRad =
            y2 * sin(2.0 * l0Rad)
            - 2.0 * 0.0167 * sin(gRad)
            + 4.0 * 0.0167 * y2 * sin(gRad) * cos(2.0 * l0Rad)
            - 0.5 * y2 * y2 * sin(4.0 * l0Rad)
            - 1.25 * 0.0167 * 0.0167 * sin(2.0 * gRad)

        let eqOfTimeHours = (eqTimeRad * 180.0 / .pi) / 15.0
        return (eqOfTimeHours, declinationDeg)
    }

    private static func asharElevationAngle(
        shadowFactor: Double,
        latitudeDeg: Double,
        declinationDeg: Double
    ) -> Double {
        let latRad = latitudeDeg * .pi / 180.0
        let decRad = declinationDeg * .pi / 180.0
        let cotValue = shadowFactor + tan(abs(latRad - decRad))
        let angleRad = atan(1.0 / cotValue)
        return angleRad * 180.0 / .pi
    }

    private static func hourAngle(
        elevationDeg: Double,
        latitudeDeg: Double,
        declinationDeg: Double
    ) -> Double {
        let elevRad = elevationDeg * .pi / 180.0
        let latRad = latitudeDeg * .pi / 180.0
        let decRad = declinationDeg * .pi / 180.0

        let cosHA =
            (sin(elevRad) - sin(latRad) * sin(decRad))
            / (cos(latRad) * cos(decRad))

        let clamped = max(-1.0, min(1.0, cosHA))
        return (acos(clamped) * 180.0 / .pi)
    }

    private static func makeDate(
        year: Int,
        month: Int,
        day: Int,
        hourFloat: Double,
        calendar: Calendar
    ) -> Date? {
        let wrappedHour = ((hourFloat.truncatingRemainder(dividingBy: 24.0)) + 24.0)
            .truncatingRemainder(dividingBy: 24.0)
        let totalMinutes = Int(round(wrappedHour * 60.0))
        let h = (totalMinutes / 60) % 24
        let m = totalMinutes % 60

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = h
        components.minute = m
        components.second = 0
        return calendar.date(from: components)
    }

    private static func normalizeDeg(_ angle: Double) -> Double {
        let res = angle.truncatingRemainder(dividingBy: 360.0)
        return res >= 0 ? res : res + 360.0
    }
}
