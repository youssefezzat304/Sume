import Foundation

struct UsageSummary: Identifiable, Equatable, Sendable {
    let id: String
    let displayName: String
    let downloadedBytes: Int64
    let uploadedBytes: Int64

    init(
        id: String,
        displayName: String,
        downloadedBytes: Int64,
        uploadedBytes: Int64
    ) {
        self.id = id
        self.displayName = displayName
        self.downloadedBytes = max(0, downloadedBytes)
        self.uploadedBytes = max(0, uploadedBytes)
    }

    var totalBytes: Int64 {
        ByteArithmetic.adding(downloadedBytes, uploadedBytes)
    }

    static let empty = UsageSummary(
        id: "total",
        displayName: "Total",
        downloadedBytes: 0,
        uploadedBytes: 0
    )
}
