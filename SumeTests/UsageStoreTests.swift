import Foundation
import Testing
@testable import SumeApp

struct UsageStoreTests {
    @Test("In-memory store merges, fetches, and deletes network records")
    func lifecycle() async throws {
        let calendar = makeCalendar()
        let timestamp = Date(timeIntervalSince1970: 100)
        let store = InMemoryUsageStore()

        try await store.add(
            TrafficDelta(
                networkID: "wifi:Home",
                timestamp: timestamp,
                uploadedBytes: 10,
                downloadedBytes: 100
            ),
            calendar: calendar
        )
        try await store.add(
            TrafficDelta(
                networkID: "wifi:Home",
                timestamp: timestamp,
                uploadedBytes: 20,
                downloadedBytes: 200
            ),
            calendar: calendar
        )

        let saved = try await store.fetchRecords()
        #expect(saved.count == 1)
        #expect(saved[0].uploadedBytes == 30)
        #expect(saved[0].downloadedBytes == 300)

        try await store.deleteAll()
        #expect(try await store.fetchRecords().isEmpty)
    }
}
