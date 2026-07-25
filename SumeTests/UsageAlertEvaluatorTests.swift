import Testing
@testable import SumeApp

struct UsageAlertEvaluatorTests {
    private let evaluator = UsageAlertEvaluator()

    @Test("No alert is emitted below the first threshold")
    func belowThreshold() {
        let result = evaluator.evaluate(
            usedBytes: 49,
            limitBytes: 100,
            alreadyDelivered: []
        )

        #expect(result.thresholdToNotify == nil)
        #expect(result.deliveredThresholds.isEmpty)
    }

    @Test("Fifty percent emits the first alert")
    func firstThreshold() {
        let result = evaluator.evaluate(
            usedBytes: 50,
            limitBytes: 100,
            alreadyDelivered: []
        )

        #expect(result.thresholdToNotify == 50)
        #expect(result.deliveredThresholds == [50])
    }

    @Test("A jump emits only the highest crossed threshold")
    func thresholdJump() {
        let result = evaluator.evaluate(
            usedBytes: 85,
            limitBytes: 100,
            alreadyDelivered: []
        )

        #expect(result.thresholdToNotify == 80)
        #expect(result.deliveredThresholds == [50, 80])
    }

    @Test("An already delivered threshold is not repeated")
    func noDuplicate() {
        let result = evaluator.evaluate(
            usedBytes: 85,
            limitBytes: 100,
            alreadyDelivered: [50, 80]
        )

        #expect(result.thresholdToNotify == nil)
        #expect(result.deliveredThresholds == [50, 80])
    }

    @Test("One hundred percent emits the final alert")
    func fullLimit() {
        let result = evaluator.evaluate(
            usedBytes: 100,
            limitBytes: 100,
            alreadyDelivered: [50, 80]
        )

        #expect(result.thresholdToNotify == 100)
        #expect(result.deliveredThresholds == [50, 80, 100])
    }

    @Test("Invalid limits never emit alerts")
    func invalidLimit() {
        let result = evaluator.evaluate(
            usedBytes: 100,
            limitBytes: 0,
            alreadyDelivered: []
        )

        #expect(result.thresholdToNotify == nil)
        #expect(result.deliveredThresholds.isEmpty)
    }
}
