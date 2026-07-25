import Foundation

struct TrafficDelta: Codable, Equatable, Sendable {
    let networkID: String
    let timestamp: Date
    let uploadedBytes: Int64
    let downloadedBytes: Int64

    init(
        networkID: String,
        timestamp: Date,
        uploadedBytes: Int64,
        downloadedBytes: Int64
    ) {
        self.networkID = networkID
        self.timestamp = timestamp
        self.uploadedBytes = max(0, uploadedBytes)
        self.downloadedBytes = max(0, downloadedBytes)
    }
}
