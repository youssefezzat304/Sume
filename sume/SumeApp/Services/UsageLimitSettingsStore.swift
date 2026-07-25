import Foundation

@MainActor
protocol UsageLimitSettingsStoring {
    func loadConfiguration() -> UsageLimitConfiguration
    func saveConfiguration(_ configuration: UsageLimitConfiguration)
    func loadAlertHistory() -> UsageAlertHistory
    func saveAlertHistory(_ history: UsageAlertHistory)
}

@MainActor
final class UserDefaultsUsageLimitSettingsStore:
    UsageLimitSettingsStoring
{
    private enum Key {
        static let configuration = "usageLimit.configuration"
        static let alertHistory = "usageLimit.alertHistory"
    }

    private let defaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadConfiguration() -> UsageLimitConfiguration {
        guard
            let data = defaults.data(forKey: Key.configuration),
            let configuration = try? decoder.decode(
                UsageLimitConfiguration.self,
                from: data
            )
        else {
            return UsageLimitConfiguration()
        }
        return UsageLimitConfiguration(
            isEnabled: configuration.isEnabled,
            monthlyLimitBytes: configuration.monthlyLimitBytes,
            renewalDay: configuration.renewalDay,
            alertsEnabled: configuration.alertsEnabled
        )
    }

    func saveConfiguration(_ configuration: UsageLimitConfiguration) {
        guard let data = try? encoder.encode(configuration) else {
            return
        }
        defaults.set(data, forKey: Key.configuration)
    }

    func loadAlertHistory() -> UsageAlertHistory {
        guard
            let data = defaults.data(forKey: Key.alertHistory),
            let history = try? decoder.decode(
                UsageAlertHistory.self,
                from: data
            )
        else {
            return .empty
        }
        return history
    }

    func saveAlertHistory(_ history: UsageAlertHistory) {
        guard let data = try? encoder.encode(history) else {
            return
        }
        defaults.set(data, forKey: Key.alertHistory)
    }
}

@MainActor
final class InMemoryUsageLimitSettingsStore:
    UsageLimitSettingsStoring
{
    private var configuration: UsageLimitConfiguration
    private var alertHistory: UsageAlertHistory

    init(
        configuration: UsageLimitConfiguration =
            UsageLimitConfiguration(),
        alertHistory: UsageAlertHistory = .empty
    ) {
        self.configuration = configuration
        self.alertHistory = alertHistory
    }

    func loadConfiguration() -> UsageLimitConfiguration {
        configuration
    }

    func saveConfiguration(_ configuration: UsageLimitConfiguration) {
        self.configuration = configuration
    }

    func loadAlertHistory() -> UsageAlertHistory {
        alertHistory
    }

    func saveAlertHistory(_ history: UsageAlertHistory) {
        alertHistory = history
    }
}
