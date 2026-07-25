import Foundation

struct UsageRecord: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let networkID: String
    let dayStart: Date
    var uploadedBytes: Int64
    var downloadedBytes: Int64

    init(
        id: UUID = UUID(),
        networkID: String,
        dayStart: Date,
        uploadedBytes: Int64,
        downloadedBytes: Int64
    ) {
        self.id = id
        self.networkID = networkID
        self.dayStart = dayStart
        self.uploadedBytes = max(0, uploadedBytes)
        self.downloadedBytes = max(0, downloadedBytes)
    }

    var totalBytes: Int64 {
        ByteArithmetic.adding(downloadedBytes, uploadedBytes)
    }
}

enum ByteArithmetic {
    static func adding(_ first: Int64, _ second: Int64) -> Int64 {
        let (result, overflowed) = first.addingReportingOverflow(second)
        return overflowed ? .max : result
    }
}
