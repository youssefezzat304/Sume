import Foundation

struct NetworkUsageTracker: Sendable {
    private struct Baseline: Sendable {
        let networkID: String
        let counters: NetworkInterfaceCounters
    }

    private var baseline: Baseline?

    mutating func observe(
        networkID: String?,
        counters: NetworkInterfaceCounters?,
        timestamp: Date = Date()
    ) -> TrafficDelta? {
        guard
            let networkID,
            networkID != NetworkIdentityResolver.offline.stableID,
            let counters
        else {
            baseline = nil
            return nil
        }

        let current = Baseline(
            networkID: networkID,
            counters: counters
        )
        defer {
            baseline = current
        }

        guard
            let baseline,
            baseline.networkID == networkID,
            baseline.counters.interfaceName == counters.interfaceName
        else {
            return nil
        }

        let downloaded = Self.positiveDifference(
            counters.receivedBytes,
            baseline.counters.receivedBytes
        )
        let uploaded = Self.positiveDifference(
            counters.sentBytes,
            baseline.counters.sentBytes
        )
        guard downloaded > 0 || uploaded > 0 else {
            return nil
        }

        return TrafficDelta(
            networkID: networkID,
            timestamp: timestamp,
            uploadedBytes: uploaded,
            downloadedBytes: downloaded
        )
    }

    private static func positiveDifference(
        _ current: UInt64,
        _ previous: UInt64
    ) -> Int64 {
        guard current >= previous else {
            return 0
        }
        let difference = current - previous
        return difference > UInt64(Int64.max)
            ? .max
            : Int64(difference)
    }
}
