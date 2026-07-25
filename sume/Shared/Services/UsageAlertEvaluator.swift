import Foundation

struct UsageAlertEvaluation: Equatable, Sendable {
    let thresholdToNotify: Int?
    let deliveredThresholds: Set<Int>
}

struct UsageAlertEvaluator: Sendable {
    let thresholds: [Int]

    init(thresholds: [Int] = [50, 80, 100]) {
        self.thresholds = thresholds.sorted()
    }

    func evaluate(
        usedBytes: Int64,
        limitBytes: Int64,
        alreadyDelivered: Set<Int>
    ) -> UsageAlertEvaluation {
        guard usedBytes >= 0, limitBytes > 0 else {
            return UsageAlertEvaluation(
                thresholdToNotify: nil,
                deliveredThresholds: alreadyDelivered
            )
        }

        let crossed = thresholds.filter { threshold in
            Self.hasCrossed(
                threshold,
                usedBytes: usedBytes,
                limitBytes: limitBytes
            )
        }
        let newlyCrossed = crossed.filter {
            !alreadyDelivered.contains($0)
        }

        return UsageAlertEvaluation(
            thresholdToNotify: newlyCrossed.max(),
            deliveredThresholds: alreadyDelivered.union(crossed)
        )
    }

    private static func hasCrossed(
        _ threshold: Int,
        usedBytes: Int64,
        limitBytes: Int64
    ) -> Bool {
        let percentage = Decimal(usedBytes) * 100
            / Decimal(limitBytes)
        return percentage >= Decimal(threshold)
    }
}
