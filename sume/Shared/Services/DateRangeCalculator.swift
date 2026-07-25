import Foundation

protocol DateRangeCalculating: Sendable {
    func range(
        for period: UsagePeriod,
        now: Date,
        calendar: Calendar
    ) -> DateInterval?
}

struct DateRangeCalculator: DateRangeCalculating {
    func range(
        for period: UsagePeriod,
        now: Date,
        calendar: Calendar
    ) -> DateInterval? {
        let start: Date?

        switch period {
        case .today:
            start = calendar.startOfDay(for: now)
        case .monthToDate:
            start = calendar.date(
                from: calendar.dateComponents([.year, .month], from: now)
            )
        case .lastThreeMonths:
            start = calendar.date(byAdding: .month, value: -3, to: now)
        case .lastSixMonths:
            start = calendar.date(byAdding: .month, value: -6, to: now)
        case .yearToDate:
            start = calendar.date(
                from: calendar.dateComponents([.year], from: now)
            )
        case .lastTwelveMonths:
            start = calendar.date(byAdding: .month, value: -12, to: now)
        case .allTime:
            return nil
        }

        guard let start else {
            return nil
        }

        return DateInterval(start: start, end: now)
    }
}
