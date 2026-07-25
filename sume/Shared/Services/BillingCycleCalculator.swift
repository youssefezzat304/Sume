import Foundation

struct BillingCycleCalculator: Sendable {
    func interval(
        containing date: Date,
        renewalDay: Int,
        calendar: Calendar
    ) -> DateInterval {
        let normalizedDay = min(31, max(1, renewalDay))
        let currentMonth = monthStart(containing: date, calendar: calendar)
        let currentCandidate = renewalDate(
            inMonthStarting: currentMonth,
            renewalDay: normalizedDay,
            calendar: calendar
        )

        let startMonth: Date
        if date >= currentCandidate {
            startMonth = currentMonth
        } else {
            startMonth = calendar.date(
                byAdding: .month,
                value: -1,
                to: currentMonth
            ) ?? currentMonth
        }

        let start = renewalDate(
            inMonthStarting: startMonth,
            renewalDay: normalizedDay,
            calendar: calendar
        )
        let nextMonth = calendar.date(
            byAdding: .month,
            value: 1,
            to: startMonth
        ) ?? start
        let end = renewalDate(
            inMonthStarting: nextMonth,
            renewalDay: normalizedDay,
            calendar: calendar
        )
        return DateInterval(start: start, end: end)
    }

    private func monthStart(
        containing date: Date,
        calendar: Calendar
    ) -> Date {
        let components = calendar.dateComponents(
            [.year, .month],
            from: date
        )
        return calendar.date(from: components)
            ?? calendar.startOfDay(for: date)
    }

    private func renewalDate(
        inMonthStarting monthStart: Date,
        renewalDay: Int,
        calendar: Calendar
    ) -> Date {
        let dayRange = calendar.range(
            of: .day,
            in: .month,
            for: monthStart
        )
        let lastDay = dayRange?.last ?? 28
        let day = min(renewalDay, lastDay)
        return calendar.date(
            byAdding: .day,
            value: day - 1,
            to: monthStart
        ) ?? monthStart
    }
}
