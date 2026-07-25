import Foundation
import Testing
@testable import SumeApp

@MainActor
struct UsageLimitViewModelTests {
    @Test("Billing progress includes only the current cycle")
    func currentCycleProgress() async throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, calendar: calendar)
        let store = InMemoryUsageStore(records: [
            UsageRecord(
                networkID: "wifi:Home",
                dayStart: try makeDate(
                    2026, 7, 20,
                    calendar: calendar
                ),
                uploadedBytes: 100_000_000,
                downloadedBytes: 400_000_000
            ),
            UsageRecord(
                networkID: "wifi:Home",
                dayStart: try makeDate(
                    2026, 7, 14,
                    calendar: calendar
                ),
                uploadedBytes: 900_000_000,
                downloadedBytes: 900_000_000
            ),
        ])
        let settings = InMemoryUsageLimitSettingsStore(
            configuration: UsageLimitConfiguration(
                isEnabled: true,
                monthlyLimitBytes: 1_000_000_000,
                renewalDay: 15,
                alertsEnabled: false
            )
        )
        let viewModel = UsageLimitViewModel(
            store: store,
            settingsStore: settings,
            calendar: calendar,
            now: { now }
        )

        await viewModel.start()

        #expect(viewModel.cycleUsage.totalBytes == 500_000_000)
        #expect(viewModel.progress == 0.5)
        #expect(
            viewModel.cycleInterval.start
                == (try makeDate(2026, 7, 15, calendar: calendar))
        )
    }

    @Test("Crossed alerts are delivered only once per billing cycle")
    func alertsOncePerCycle() async throws {
        let calendar = makeCalendar()
        let now = try makeDate(2026, 7, 25, calendar: calendar)
        let store = InMemoryUsageStore(records: [
            UsageRecord(
                networkID: "wifi:Home",
                dayStart: try makeDate(
                    2026, 7, 20,
                    calendar: calendar
                ),
                uploadedBytes: 100_000_000,
                downloadedBytes: 750_000_000
            ),
        ])
        let settings = InMemoryUsageLimitSettingsStore(
            configuration: UsageLimitConfiguration(
                isEnabled: true,
                monthlyLimitBytes: 1_000_000_000,
                renewalDay: 1,
                alertsEnabled: true
            )
        )
        let notifications = RecordingUsageNotificationService()
        let viewModel = UsageLimitViewModel(
            store: store,
            settingsStore: settings,
            notificationService: notifications,
            calendar: calendar,
            now: { now }
        )

        await viewModel.start()
        await viewModel.refresh()

        #expect(notifications.sentThresholds == [80])
        #expect(
            settings.loadAlertHistory().deliveredThresholds
                == [50, 80]
        )
    }

    @Test("Settings changes are persisted")
    func settingsPersist() {
        let settings = InMemoryUsageLimitSettingsStore()
        let viewModel = UsageLimitViewModel(
            store: InMemoryUsageStore(),
            settingsStore: settings
        )

        viewModel.setEnabled(true)
        viewModel.setLimitGigabytes(42)
        viewModel.setRenewalDay(31)

        let saved = settings.loadConfiguration()
        #expect(saved.isEnabled)
        #expect(saved.limitGigabytes == 42)
        #expect(saved.renewalDay == 31)
    }
}

@MainActor
private final class RecordingUsageNotificationService:
    UsageNotificationProviding
{
    private(set) var sentThresholds: [Int] = []

    func authorizationStatus() async -> UsageNotificationAuthorization {
        .authorized
    }

    func requestAuthorization() async throws -> Bool {
        true
    }

    func sendUsageAlert(
        threshold: Int,
        usedBytes: Int64,
        limitBytes: Int64,
        cycleStart: Date
    ) async throws {
        sentThresholds.append(threshold)
    }
}
