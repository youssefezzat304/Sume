import Foundation
import Testing
@testable import SumeApp

struct DateRangeCalculatorTests {
    private let calculator = DateRangeCalculator()

    @Test("Today starts at the local beginning of day")
    func today() throws {
        let calendar = makeCalendar()
        let now = try makeDate(
            2026, 7, 25, hour: 16, minute: 30, calendar: calendar
        )
        let expected = try makeDate(2026, 7, 25, calendar: calendar)
        let range = try #require(
            calculator.range(for: .today, now: now, calendar: calendar)
        )

        #expect(range.start == expected)
        #expect(range.end == now)
    }

    @Test("Month to date starts on the first of the month")
    func monthToDate() throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, hour: 8, calendar: calendar)
        let expected = try makeDate(2026, 7, 1, calendar: calendar)
        let range = try #require(
            calculator.range(for: .monthToDate, now: now, calendar: calendar)
        )

        #expect(range.start == expected)
        #expect(range.end == now)
    }

    @Test("Last three months is a rolling calendar interval")
    func lastThreeMonths() throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, hour: 8, calendar: calendar)
        let expected = try makeDate(
            2026, 4, 25, hour: 8, calendar: calendar
        )
        let range = try #require(
            calculator.range(
                for: .lastThreeMonths,
                now: now,
                calendar: calendar
            )
        )

        #expect(range.start == expected)
    }

    @Test("Last six months is a rolling calendar interval")
    func lastSixMonths() throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, hour: 8, calendar: calendar)
        let expected = try makeDate(
            2026, 1, 25, hour: 8, calendar: calendar
        )
        let range = try #require(
            calculator.range(
                for: .lastSixMonths,
                now: now,
                calendar: calendar
            )
        )

        #expect(range.start == expected)
    }

    @Test("Year to date starts on January first")
    func yearToDate() throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, hour: 8, calendar: calendar)
        let expected = try makeDate(2026, 1, 1, calendar: calendar)
        let range = try #require(
            calculator.range(for: .yearToDate, now: now, calendar: calendar)
        )

        #expect(range.start == expected)
    }

    @Test("Last twelve months is a rolling calendar interval")
    func lastTwelveMonths() throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, hour: 8, calendar: calendar)
        let expected = try makeDate(
            2025, 7, 25, hour: 8, calendar: calendar
        )
        let range = try #require(
            calculator.range(
                for: .lastTwelveMonths,
                now: now,
                calendar: calendar
            )
        )

        #expect(range.start == expected)
    }

    @Test("All time has no lower date bound")
    func allTime() throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, calendar: calendar)

        #expect(
            calculator.range(for: .allTime, now: now, calendar: calendar)
                == nil
        )
    }

    @Test("Month and year boundaries use the new local period")
    func monthAndYearBoundaries() throws {
        let calendar = makeCalendar()
        let now = try makeDate(
            2026, 1, 1, hour: 0, minute: 1, calendar: calendar
        )
        let expected = try makeDate(2026, 1, 1, calendar: calendar)
        let monthRange = try #require(
            calculator.range(for: .monthToDate, now: now, calendar: calendar)
        )
        let yearRange = try #require(
            calculator.range(for: .yearToDate, now: now, calendar: calendar)
        )

        #expect(monthRange.start == expected)
        #expect(yearRange.start == expected)
    }

    @Test("Leap day rolls back twelve months safely")
    func leapYear() throws {
        let calendar = makeCalendar()
        let now = try makeDate(
            2024, 2, 29, hour: 12, calendar: calendar
        )
        let expected = try makeDate(
            2023, 2, 28, hour: 12, calendar: calendar
        )
        let range = try #require(
            calculator.range(
                for: .lastTwelveMonths,
                now: now,
                calendar: calendar
            )
        )

        #expect(range.start == expected)
    }

    @Test("Today respects a daylight-saving calendar boundary")
    func daylightSavingBoundary() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin") ?? .current
        let now = try makeDate(
            2024, 3, 31, hour: 13, calendar: calendar
        )
        let expected = try makeDate(2024, 3, 31, calendar: calendar)
        let range = try #require(
            calculator.range(for: .today, now: now, calendar: calendar)
        )

        #expect(range.start == expected)
    }
}

enum DateTestError: Error {
    case invalidDate
}

func makeCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
    return calendar
}

func makeDate(
    _ year: Int,
    _ month: Int,
    _ day: Int,
    hour: Int = 0,
    minute: Int = 0,
    calendar: Calendar
) throws -> Date {
    var components = DateComponents()
    components.calendar = calendar
    components.timeZone = calendar.timeZone
    components.year = year
    components.month = month
    components.day = day
    components.hour = hour
    components.minute = minute

    guard let date = calendar.date(from: components) else {
        throw DateTestError.invalidDate
    }
    return date
}
