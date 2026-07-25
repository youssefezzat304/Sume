import Foundation

protocol UsageStore: Sendable {
    func add(_ delta: TrafficDelta, calendar: Calendar) async throws
    func fetchRecords(in interval: DateInterval?) async throws -> [UsageRecord]
    func replaceAll(with records: [UsageRecord]) async throws
    func deleteAll() async throws
}

extension UsageStore {
    func fetchRecords() async throws -> [UsageRecord] {
        try await fetchRecords(in: nil)
    }
}

actor InMemoryUsageStore: UsageStore {
    private var records: [UsageRecord]

    init(records: [UsageRecord] = []) {
        self.records = records
    }

    func add(_ delta: TrafficDelta, calendar: Calendar) async throws {
        let dayStart = calendar.startOfDay(for: delta.timestamp)
        if let index = records.firstIndex(where: {
            $0.networkID == delta.networkID
                && $0.dayStart == dayStart
        }) {
            records[index].uploadedBytes = ByteArithmetic.adding(
                records[index].uploadedBytes,
                delta.uploadedBytes
            )
            records[index].downloadedBytes = ByteArithmetic.adding(
                records[index].downloadedBytes,
                delta.downloadedBytes
            )
        } else {
            records.append(
                UsageRecord(
                    networkID: delta.networkID,
                    dayStart: dayStart,
                    uploadedBytes: delta.uploadedBytes,
                    downloadedBytes: delta.downloadedBytes
                )
            )
        }
    }

    func fetchRecords(
        in interval: DateInterval?
    ) async throws -> [UsageRecord] {
        records
            .filter { record in
                guard let interval else {
                    return true
                }
                return record.dayStart >= interval.start
                    && record.dayStart <= interval.end
            }
            .sorted { $0.dayStart < $1.dayStart }
    }

    func replaceAll(with records: [UsageRecord]) async throws {
        self.records = records
    }

    func deleteAll() async throws {
        records.removeAll()
    }
}

enum UsageStoreError: Error, LocalizedError, Sendable {
    case openFailed(String)
    case schemaFailed(String)
    case writeFailed(String)
    case readFailed(String)

    var errorDescription: String? {
        switch self {
        case .openFailed(let message),
             .schemaFailed(let message),
             .writeFailed(let message),
             .readFailed(let message):
            message
        }
    }
}

struct UnavailableUsageStore: UsageStore {
    let error: UsageStoreError

    func add(_ delta: TrafficDelta, calendar: Calendar) async throws {
        throw error
    }

    func fetchRecords(
        in interval: DateInterval?
    ) async throws -> [UsageRecord] {
        throw error
    }

    func replaceAll(with records: [UsageRecord]) async throws {
        throw error
    }

    func deleteAll() async throws {
        throw error
    }
}
