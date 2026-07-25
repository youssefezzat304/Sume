import Foundation
import Testing
@testable import SumeApp

struct UsageAggregatorTests {
    private let aggregator = UsageAggregator()
    private let home = NetworkIdentity(
        stableID: "wifi:Home",
        displayName: "Home",
        interfaceType: .wifi
    )
    private let eduroam = NetworkIdentity(
        stableID: "wifi:eduroam",
        displayName: "eduroam",
        interfaceType: .wifi
    )

    @Test("Filtering includes only records in the selected period")
    func filtering() throws {
        let calendar = makeCalendar()
        let now = try makeDate(
            2026, 7, 25, hour: 16, calendar: calendar
        )
        let records = [
            record(
                networkID: home.id,
                date: try makeDate(2026, 7, 25, calendar: calendar),
                downloaded: 100,
                uploaded: 10
            ),
            record(
                networkID: home.id,
                date: try makeDate(2026, 7, 24, calendar: calendar),
                downloaded: 200,
                uploaded: 20
            ),
        ]

        let filtered = aggregator.filteredRecords(
            records,
            for: .today,
            now: now,
            calendar: calendar
        )

        #expect(filtered.count == 1)
        #expect(filtered.first?.downloadedBytes == 100)
    }

    @Test("Totals combine downloaded, uploaded, and overall bytes")
    func totals() {
        let total = aggregator.totalUsage(
            for: [
                record(
                    networkID: home.id,
                    downloaded: 1_000,
                    uploaded: 100
                ),
                record(
                    networkID: eduroam.id,
                    downloaded: 2_000,
                    uploaded: 300
                ),
            ]
        )

        #expect(total.downloadedBytes == 3_000)
        #expect(total.uploadedBytes == 400)
        #expect(total.totalBytes == 3_400)
    }

    @Test("Network groups combine days and sort by total usage")
    func groupingByNetwork() {
        let groups = aggregator.groupByNetwork(
            [
                record(
                    networkID: home.id,
                    downloaded: 100,
                    uploaded: 10
                ),
                record(
                    networkID: home.id,
                    downloaded: 200,
                    uploaded: 20
                ),
                record(
                    networkID: eduroam.id,
                    downloaded: 900,
                    uploaded: 90
                ),
            ],
            identities: [home, eduroam]
        )

        #expect(groups.map(\.displayName) == ["eduroam", "Home"])
        #expect(groups[1].totalBytes == 330)
    }

    @Test("Daily groups combine networks and sort chronologically")
    func groupingByDay() throws {
        let calendar = makeCalendar()
        let firstDay = try makeDate(2026, 7, 24, calendar: calendar)
        let secondDay = try makeDate(2026, 7, 25, calendar: calendar)

        let points = aggregator.groupByDay([
            record(
                networkID: home.id,
                date: secondDay,
                downloaded: 200,
                uploaded: 20
            ),
            record(
                networkID: home.id,
                date: firstDay,
                downloaded: 100,
                uploaded: 10
            ),
            record(
                networkID: eduroam.id,
                date: firstDay,
                downloaded: 300,
                uploaded: 30
            ),
        ])

        #expect(points.map(\.dayStart) == [firstDay, secondDay])
        #expect(points[0].downloadedBytes == 400)
        #expect(points[0].uploadedBytes == 40)
        #expect(points[1].totalBytes == 220)
    }

    @Test("Unknown networks retain their stable identifier")
    func unknownIdentity() {
        let groups = aggregator.groupByNetwork(
            [
                record(
                    networkID: "unknown.network",
                    downloaded: 10,
                    uploaded: 5
                ),
            ],
            identities: []
        )

        #expect(groups.first?.displayName == "unknown.network")
    }

    @Test("Empty input produces zero totals and no groups")
    func emptyInput() {
        #expect(aggregator.totalUsage(for: []).totalBytes == 0)
        #expect(aggregator.groupByNetwork([], identities: []).isEmpty)
        #expect(aggregator.groupByDay([]).isEmpty)
    }

    @Test("Large byte totals saturate instead of overflowing")
    func largeValues() {
        let total = aggregator.totalUsage(
            for: [
                record(
                    networkID: home.id,
                    downloaded: .max,
                    uploaded: 1
                ),
                record(
                    networkID: home.id,
                    downloaded: 1,
                    uploaded: .max
                ),
            ]
        )

        #expect(total.downloadedBytes == .max)
        #expect(total.uploadedBytes == .max)
        #expect(total.totalBytes == .max)
    }

    private func record(
        networkID: String,
        date: Date = Date(timeIntervalSince1970: 0),
        downloaded: Int64,
        uploaded: Int64
    ) -> UsageRecord {
        UsageRecord(
            networkID: networkID,
            dayStart: date,
            uploadedBytes: uploaded,
            downloadedBytes: downloaded
        )
    }
}
