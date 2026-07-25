import Foundation
import Testing
@testable import SumeApp

@MainActor
struct DashboardViewModelTests {
    @Test("Menu-bar totals always represent today")
    func todaySummary() async throws {
        let calendar = makeCalendar()
        let now = try makeDate(
            2026, 7, 25, hour: 12, calendar: calendar
        )
        let store = InMemoryUsageStore(
            records: [
                UsageRecord(
                    networkID: "wifi:Home",
                    dayStart: try makeDate(
                        2026, 7, 25,
                        calendar: calendar
                    ),
                    uploadedBytes: 10,
                    downloadedBytes: 100
                ),
                UsageRecord(
                    networkID: "wifi:Home",
                    dayStart: try makeDate(
                        2026, 7, 24,
                        calendar: calendar
                    ),
                    uploadedBytes: 20,
                    downloadedBytes: 200
                ),
            ]
        )
        let viewModel = DashboardViewModel(
            store: store,
            calendar: calendar,
            now: { now }
        )

        await viewModel.refreshUsage()

        #expect(viewModel.selectedPeriod == .monthToDate)
        #expect(viewModel.totalSummary.downloadedBytes == 300)
        #expect(viewModel.totalSummary.uploadedBytes == 30)
        #expect(viewModel.todaySummary.downloadedBytes == 100)
        #expect(viewModel.todaySummary.uploadedBytes == 10)
    }
}
