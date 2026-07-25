import Foundation

struct DailyUsagePoint: Identifiable, Equatable, Sendable {
    let dayStart: Date
    let downloadedBytes: Int64
    let uploadedBytes: Int64

    var id: Date {
        dayStart
    }

    var totalBytes: Int64 {
        ByteArithmetic.adding(downloadedBytes, uploadedBytes)
    }
}
