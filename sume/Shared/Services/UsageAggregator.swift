import Foundation

struct UsageAggregator: Sendable {
    private let dateRangeCalculator: any DateRangeCalculating

    init(dateRangeCalculator: any DateRangeCalculating = DateRangeCalculator()) {
        self.dateRangeCalculator = dateRangeCalculator
    }

    func filteredRecords(
        _ records: [UsageRecord],
        for period: UsagePeriod,
        now: Date,
        calendar: Calendar
    ) -> [UsageRecord] {
        guard let range = dateRangeCalculator.range(
            for: period,
            now: now,
            calendar: calendar
        ) else {
            return records
        }

        return records.filter {
            $0.dayStart >= range.start && $0.dayStart <= range.end
        }
    }

    func totalUsage(for records: [UsageRecord]) -> UsageSummary {
        let totals = accumulate(records)
        return UsageSummary(
            id: "total",
            displayName: "Total",
            downloadedBytes: totals.downloaded,
            uploadedBytes: totals.uploaded
        )
    }

    func groupByNetwork(
        _ records: [UsageRecord],
        identities: [NetworkIdentity]
    ) -> [UsageSummary] {
        let names = Dictionary(
            uniqueKeysWithValues: identities.map {
                ($0.stableID, $0.displayName)
            }
        )
        return group(
            records,
            key: \.networkID,
            displayName: { names[$0] ?? $0 }
        )
    }

    func groupByDay(_ records: [UsageRecord]) -> [DailyUsagePoint] {
        var totals: [Date: (downloaded: Int64, uploaded: Int64)] = [:]

        for record in records {
            let existing = totals[record.dayStart] ?? (0, 0)
            totals[record.dayStart] = (
                ByteArithmetic.adding(
                    existing.downloaded,
                    record.downloadedBytes
                ),
                ByteArithmetic.adding(
                    existing.uploaded,
                    record.uploadedBytes
                )
            )
        }

        return totals.map { dayStart, bytes in
            DailyUsagePoint(
                dayStart: dayStart,
                downloadedBytes: bytes.downloaded,
                uploadedBytes: bytes.uploaded
            )
        }
        .sorted { $0.dayStart < $1.dayStart }
    }

    private func group(
        _ records: [UsageRecord],
        key: KeyPath<UsageRecord, String>,
        displayName: (String) -> String
    ) -> [UsageSummary] {
        var grouped: [String: ByteAccumulator] = [:]

        for record in records {
            let identifier = record[keyPath: key]
            var total = grouped[identifier, default: ByteAccumulator()]
            total.add(record)
            grouped[identifier] = total
        }

        return grouped.map { identifier, total in
            UsageSummary(
                id: identifier,
                displayName: displayName(identifier),
                downloadedBytes: total.downloaded,
                uploadedBytes: total.uploaded
            )
        }
        .sorted {
            if $0.totalBytes == $1.totalBytes {
                return $0.displayName.localizedCaseInsensitiveCompare(
                    $1.displayName
                ) == .orderedAscending
            }
            return $0.totalBytes > $1.totalBytes
        }
    }

    private func accumulate(_ records: [UsageRecord]) -> ByteAccumulator {
        records.reduce(into: ByteAccumulator()) { result, record in
            result.add(record)
        }
    }
}

private struct ByteAccumulator {
    var downloaded: Int64 = 0
    var uploaded: Int64 = 0

    mutating func add(_ record: UsageRecord) {
        downloaded = ByteArithmetic.adding(
            downloaded,
            record.downloadedBytes
        )
        uploaded = ByteArithmetic.adding(
            uploaded,
            record.uploadedBytes
        )
    }
}
