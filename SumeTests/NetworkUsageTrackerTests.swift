import Foundation
import Testing
@testable import SumeApp

struct NetworkUsageTrackerTests {
    @Test("The first counter observation only establishes a baseline")
    func initialBaseline() {
        var tracker = NetworkUsageTracker()

        let delta = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 100, sent: 20)
        )

        #expect(delta == nil)
    }

    @Test("Positive counter changes produce actual byte deltas")
    func positiveChanges() throws {
        var tracker = NetworkUsageTracker()
        _ = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 100, sent: 20)
        )

        let observed = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 175, sent: 45)
        )
        let delta = try #require(observed)

        #expect(delta.downloadedBytes == 75)
        #expect(delta.uploadedBytes == 25)
    }

    @Test("Duplicate counters never create usage")
    func duplicates() {
        var tracker = NetworkUsageTracker()
        _ = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 100, sent: 20)
        )

        #expect(
            tracker.observe(
                networkID: "wifi:Home",
                counters: counters(received: 100, sent: 20)
            ) == nil
        )
    }

    @Test("A counter reset never creates negative or wrapped usage")
    func counterReset() throws {
        var tracker = NetworkUsageTracker()
        _ = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 1_000, sent: 500)
        )
        _ = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 10, sent: 5)
        )

        let observed = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 30, sent: 15)
        )
        let delta = try #require(observed)
        #expect(delta.downloadedBytes == 20)
        #expect(delta.uploadedBytes == 10)
    }

    @Test("A network transition starts a new baseline")
    func networkTransition() throws {
        var tracker = NetworkUsageTracker()
        _ = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 100, sent: 20)
        )
        let transition = tracker.observe(
            networkID: "wifi:eduroam",
            counters: counters(received: 150, sent: 40)
        )
        let observed = tracker.observe(
            networkID: "wifi:eduroam",
            counters: counters(received: 170, sent: 50)
        )
        let delta = try #require(observed)

        #expect(transition == nil)
        #expect(delta.networkID == "wifi:eduroam")
        #expect(delta.downloadedBytes + delta.uploadedBytes == 30)
    }

    @Test("An interface transition starts a new baseline")
    func interfaceTransition() {
        var tracker = NetworkUsageTracker()
        _ = tracker.observe(
            networkID: "ethernet",
            counters: counters(
                interface: "en0",
                received: 100,
                sent: 20
            )
        )

        #expect(
            tracker.observe(
                networkID: "ethernet",
                counters: counters(
                    interface: "en5",
                    received: 500,
                    sent: 80
                )
            ) == nil
        )
    }

    @Test("Going offline clears the old baseline")
    func offline() {
        var tracker = NetworkUsageTracker()
        _ = tracker.observe(
            networkID: "wifi:Home",
            counters: counters(received: 100, sent: 20)
        )
        _ = tracker.observe(networkID: nil, counters: nil)

        #expect(
            tracker.observe(
                networkID: "wifi:Home",
                counters: counters(received: 200, sent: 50)
            ) == nil
        )
    }

    private func counters(
        interface: String = "en0",
        received: UInt64,
        sent: UInt64
    ) -> NetworkInterfaceCounters {
        NetworkInterfaceCounters(
            interfaceName: interface,
            receivedBytes: received,
            sentBytes: sent
        )
    }
}
