import Foundation

enum UsagePeriod: String, CaseIterable, Identifiable, Sendable {
    case today
    case monthToDate
    case lastThreeMonths
    case lastSixMonths
    case yearToDate
    case lastTwelveMonths
    case allTime

    var id: Self { self }

    var displayName: String {
        switch self {
        case .today:
            "Today"
        case .monthToDate:
            "Month to Date"
        case .lastThreeMonths:
            "Last 3 Months"
        case .lastSixMonths:
            "Last 6 Months"
        case .yearToDate:
            "Year to Date"
        case .lastTwelveMonths:
            "Last 12 Months"
        case .allTime:
            "All Time"
        }
    }
}
