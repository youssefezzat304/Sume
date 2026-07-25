import Foundation
import Testing
@testable import SumeApp

struct SQLiteUsageStoreTests {
    @Test("Records persist after reopening the SQLite store")
    func persistenceAfterReopening() async throws {
        let fixture = try DatabaseFixture()
        defer { fixture.remove() }
        let calendar = makeCalendar()
        let timestamp = try makeDate(2026, 7, 25, calendar: calendar)

        let firstStore = try SQLiteUsageStore(
            databaseURL: fixture.databaseURL
        )
        try await firstStore.add(
            delta(
                networkID: "wifi:Home",
                timestamp: timestamp,
                uploaded: 10,
                downloaded: 100
            ),
            calendar: calendar
        )

        let reopenedStore = try SQLiteUsageStore(
            databaseURL: fixture.databaseURL
        )
        let records = try await reopenedStore.fetchRecords()

        #expect(records.count == 1)
        #expect(records[0].uploadedBytes == 10)
        #expect(records[0].downloadedBytes == 100)
    }

    @Test("Multiple deltas merge into one daily network record")
    func mergesDailyDeltas() async throws {
        let fixture = try DatabaseFixture()
        defer { fixture.remove() }
        let calendar = makeCalendar()
        let timestamp = try makeDate(
            2026, 7, 25, hour: 10, calendar: calendar
        )
        let store = try SQLiteUsageStore(databaseURL: fixture.databaseURL)

        for _ in 0..<3 {
            try await store.add(
                delta(
                    networkID: "wifi:Home",
                    timestamp: timestamp,
                    uploaded: 10,
                    downloaded: 100
                ),
                calendar: calendar
            )
        }

        let records = try await store.fetchRecords()
        #expect(records.count == 1)
        #expect(records[0].uploadedBytes == 30)
        #expect(records[0].downloadedBytes == 300)
    }

    @Test("Different networks remain independently grouped")
    func networkKeys() async throws {
        let fixture = try DatabaseFixture()
        defer { fixture.remove() }
        let calendar = makeCalendar()
        let timestamp = try makeDate(2026, 7, 25, calendar: calendar)
        let store = try SQLiteUsageStore(databaseURL: fixture.databaseURL)

        try await store.add(
            delta(networkID: "wifi:Home", timestamp: timestamp),
            calendar: calendar
        )
        try await store.add(
            delta(networkID: "wifi:eduroam", timestamp: timestamp),
            calendar: calendar
        )

        let records = try await store.fetchRecords()
        #expect(records.count == 2)
        #expect(Set(records.map(\.networkID)).count == 2)
    }

    @Test("Date interval queries include only matching days")
    func dateRangeQuery() async throws {
        let fixture = try DatabaseFixture()
        defer { fixture.remove() }
        let calendar = makeCalendar()
        let store = try SQLiteUsageStore(databaseURL: fixture.databaseURL)
        let first = try makeDate(2026, 7, 1, calendar: calendar)
        let second = try makeDate(2026, 7, 2, calendar: calendar)

        try await store.add(delta(timestamp: first), calendar: calendar)
        try await store.add(delta(timestamp: second), calendar: calendar)

        let records = try await store.fetchRecords(
            in: DateInterval(start: second, end: second)
        )
        #expect(records.count == 1)
        #expect(records[0].dayStart == second)
    }

    @Test("Delete all removes persisted records")
    func deleteAll() async throws {
        let fixture = try DatabaseFixture()
        defer { fixture.remove() }
        let store = try SQLiteUsageStore(databaseURL: fixture.databaseURL)

        try await store.add(delta(), calendar: makeCalendar())
        try await store.deleteAll()

        #expect(try await store.fetchRecords().isEmpty)
    }

    @Test("Large Int64 values saturate without overflowing")
    func largeValues() async throws {
        let fixture = try DatabaseFixture()
        defer { fixture.remove() }
        let calendar = makeCalendar()
        let store = try SQLiteUsageStore(databaseURL: fixture.databaseURL)

        try await store.add(
            delta(uploaded: .max, downloaded: .max),
            calendar: calendar
        )
        try await store.add(
            delta(uploaded: 100, downloaded: 100),
            calendar: calendar
        )

        let record = try #require(try await store.fetchRecords().first)
        #expect(record.uploadedBytes == .max)
        #expect(record.downloadedBytes == .max)
    }

    @Test("Concurrent store connections do not lose bytes")
    func concurrentWrites() async throws {
        let fixture = try DatabaseFixture()
        defer { fixture.remove() }
        let calendar = makeCalendar()
        let firstStore = try SQLiteUsageStore(
            databaseURL: fixture.databaseURL
        )
        let secondStore = try SQLiteUsageStore(
            databaseURL: fixture.databaseURL
        )

        try await withThrowingTaskGroup(of: Void.self) { group in
            for index in 0..<50 {
                let store = index.isMultiple(of: 2)
                    ? firstStore
                    : secondStore
                group.addTask {
                    try await store.add(
                        delta(uploaded: 2, downloaded: 3),
                        calendar: calendar
                    )
                }
            }
            try await group.waitForAll()
        }

        let record = try #require(
            try await firstStore.fetchRecords().first
        )
        #expect(record.uploadedBytes == 100)
        #expect(record.downloadedBytes == 150)
    }

    private func delta(
        networkID: String = "wifi:Home",
        timestamp: Date = Date(timeIntervalSince1970: 1_700_000_000),
        uploaded: Int64 = 10,
        downloaded: Int64 = 100
    ) -> TrafficDelta {
        TrafficDelta(
            networkID: networkID,
            timestamp: timestamp,
            uploadedBytes: uploaded,
            downloadedBytes: downloaded
        )
    }
}

private struct DatabaseFixture {
    let directoryURL: URL
    let databaseURL: URL

    init() throws {
        directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "SumeTests-\(UUID().uuidString)",
                isDirectory: true
            )
        databaseURL = directoryURL.appendingPathComponent("usage.sqlite3")
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
    }

    func remove() {
        try? FileManager.default.removeItem(at: directoryURL)
    }
}
