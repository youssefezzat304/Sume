import Foundation

struct UsageLimitConfiguration: Codable, Equatable, Sendable {
    static let bytesPerGigabyte: Int64 = 1_000_000_000

    var isEnabled: Bool
    var monthlyLimitBytes: Int64
    var renewalDay: Int
    var alertsEnabled: Bool

    init(
        isEnabled: Bool = false,
        monthlyLimitBytes: Int64 = 100 * bytesPerGigabyte,
        renewalDay: Int = 1,
        alertsEnabled: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.monthlyLimitBytes = max(Self.bytesPerGigabyte, monthlyLimitBytes)
        self.renewalDay = min(31, max(1, renewalDay))
        self.alertsEnabled = alertsEnabled
    }

    var limitGigabytes: Int64 {
        max(1, monthlyLimitBytes / Self.bytesPerGigabyte)
    }
}

struct UsageAlertHistory: Codable, Equatable, Sendable {
    var cycleStart: Date?
    var deliveredThresholds: Set<Int>

    static let empty = UsageAlertHistory(
        cycleStart: nil,
        deliveredThresholds: []
    )
}
