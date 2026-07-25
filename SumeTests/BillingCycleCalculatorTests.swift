import Foundation
import Testing
@testable import SumeApp

struct BillingCycleCalculatorTests {
    private let calculator = BillingCycleCalculator()

    @Test("Cycle starts on the configured renewal day")
    func configuredRenewalDay() throws {
        let calendar = makeCalendar()
        let date = try makeDate(2026, 7, 25, calendar: calendar)
        let interval = calculator.interval(
            containing: date,
            renewalDay: 15,
            calendar: calendar
        )

        #expect(
            interval.start
                == (try makeDate(2026, 7, 15, calendar: calendar))
        )
        #expect(
            interval.end
                == (try makeDate(2026, 8, 15, calendar: calendar))
        )
    }

    @Test("Date before renewal belongs to the previous cycle")
    func beforeRenewal() throws {
        let calendar = makeCalendar()
        let date = try makeDate(2026, 7, 10, calendar: calendar)
        let interval = calculator.interval(
            containing: date,
            renewalDay: 15,
            calendar: calendar
        )

        #expect(
            interval.start
                == (try makeDate(2026, 6, 15, calendar: calendar))
        )
        #expect(
            interval.end
                == (try makeDate(2026, 7, 15, calendar: calendar))
        )
    }

    @Test("Renewal day clamps to February in a leap year")
    func leapFebruary() throws {
        let calendar = makeCalendar()
        let date = try makeDate(2024, 2, 29, hour: 12, calendar: calendar)
        let interval = calculator.interval(
            containing: date,
            renewalDay: 31,
            calendar: calendar
        )

        #expect(
            interval.start
                == (try makeDate(2024, 2, 29, calendar: calendar))
        )
        #expect(
            interval.end
                == (try makeDate(2024, 3, 31, calendar: calendar))
        )
    }

    @Test("Renewal day clamps to February in a common year")
    func commonFebruary() throws {
        let calendar = makeCalendar()
        let date = try makeDate(2025, 2, 28, hour: 12, calendar: calendar)
        let interval = calculator.interval(
            containing: date,
            renewalDay: 31,
            calendar: calendar
        )

        #expect(
            interval.start
                == (try makeDate(2025, 2, 28, calendar: calendar))
        )
        #expect(
            interval.end
                == (try makeDate(2025, 3, 31, calendar: calendar))
        )
    }

    @Test("Exact renewal instant starts a new cycle")
    func exactRenewalInstant() throws {
        let calendar = makeCalendar()
        let date = try makeDate(2026, 7, 15, calendar: calendar)
        let interval = calculator.interval(
            containing: date,
            renewalDay: 15,
            calendar: calendar
        )

        #expect(interval.start == date)
    }
}
