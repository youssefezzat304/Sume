import Combine
import Foundation

@MainActor
final class UsageLimitViewModel: ObservableObject {
    @Published private(set) var configuration: UsageLimitConfiguration
    @Published private(set) var cycleInterval: DateInterval
    @Published private(set) var cycleUsage: UsageSummary = .empty
    @Published private(set) var notificationAuthorization:
        UsageNotificationAuthorization = .notDetermined
    @Published private(set) var errorMessage: String?

    private let store: any UsageStore
    private let settingsStore: any UsageLimitSettingsStoring
    private let notificationService: any UsageNotificationProviding
    private let calculator: BillingCycleCalculator
    private let aggregator: UsageAggregator
    private let calendar: Calendar
    private let now: () -> Date
    private var alertHistory: UsageAlertHistory
    private var refreshTask: Task<Void, Never>?
    private var isEvaluatingAlerts = false

    init(
        store: any UsageStore,
        settingsStore: any UsageLimitSettingsStoring =
            InMemoryUsageLimitSettingsStore(),
        notificationService: any UsageNotificationProviding =
            DisabledUsageNotificationService(),
        calculator: BillingCycleCalculator = BillingCycleCalculator(),
        aggregator: UsageAggregator = UsageAggregator(),
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.store = store
        self.settingsStore = settingsStore
        self.notificationService = notificationService
        self.calculator = calculator
        self.aggregator = aggregator
        self.calendar = calendar
        self.now = now
        let loadedConfiguration = settingsStore.loadConfiguration()
        configuration = loadedConfiguration
        alertHistory = settingsStore.loadAlertHistory()
        cycleInterval = calculator.interval(
            containing: now(),
            renewalDay: loadedConfiguration.renewalDay,
            calendar: calendar
        )
    }

    var progress: Double {
        guard configuration.monthlyLimitBytes > 0 else {
            return 0
        }
        return Double(cycleUsage.totalBytes)
            / Double(configuration.monthlyLimitBytes)
    }

    var displayedProgress: Double {
        min(1, max(0, progress))
    }

    var progressPercentage: Int {
        Int((progress * 100).rounded(.down))
    }

    func start() async {
        notificationAuthorization =
            await notificationService.authorizationStatus()
        await refresh()
    }

    func refresh() async {
        let currentDate = now()
        let interval = calculator.interval(
            containing: currentDate,
            renewalDay: configuration.renewalDay,
            calendar: calendar
        )
        cycleInterval = interval

        guard configuration.isEnabled else {
            cycleUsage = .empty
            errorMessage = nil
            return
        }

        do {
            let records = try await store.fetchRecords(in: interval)
            cycleUsage = aggregator.totalUsage(for: records)
            errorMessage = nil
            await evaluateAlerts()
        } catch {
            cycleUsage = .empty
            errorMessage = error.localizedDescription
        }
    }

    func setEnabled(_ enabled: Bool) {
        configuration.isEnabled = enabled
        persistConfigurationAndRefresh()
    }

    func setLimitGigabytes(_ gigabytes: Int64) {
        let maximum = Int64.max
            / UsageLimitConfiguration.bytesPerGigabyte
        let normalized = min(maximum, max(1, gigabytes))
        configuration.monthlyLimitBytes = normalized
            * UsageLimitConfiguration.bytesPerGigabyte
        persistConfigurationAndRefresh()
    }

    func setRenewalDay(_ day: Int) {
        configuration.renewalDay = min(31, max(1, day))
        persistConfigurationAndRefresh()
    }

    func setAlertsEnabled(_ enabled: Bool) async {
        if !enabled {
            configuration.alertsEnabled = false
            settingsStore.saveConfiguration(configuration)
            errorMessage = nil
            return
        }

        do {
            let granted = try await notificationService
                .requestAuthorization()
            notificationAuthorization = granted ? .authorized : .denied
            configuration.alertsEnabled = granted
            settingsStore.saveConfiguration(configuration)
            errorMessage = granted
                ? nil
                : "Notification permission was not granted."
            if granted {
                await refresh()
            }
        } catch {
            configuration.alertsEnabled = false
            settingsStore.saveConfiguration(configuration)
            errorMessage = error.localizedDescription
        }
    }

    private func persistConfigurationAndRefresh() {
        settingsStore.saveConfiguration(configuration)
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            await self?.refresh()
        }
    }

    private func evaluateAlerts() async {
        guard
            configuration.alertsEnabled,
            notificationAuthorization == .authorized,
            !isEvaluatingAlerts
        else {
            return
        }

        isEvaluatingAlerts = true
        defer { isEvaluatingAlerts = false }

        if alertHistory.cycleStart != cycleInterval.start {
            alertHistory = UsageAlertHistory(
                cycleStart: cycleInterval.start,
                deliveredThresholds: []
            )
            settingsStore.saveAlertHistory(alertHistory)
        }

        let evaluation = UsageAlertEvaluator().evaluate(
            usedBytes: cycleUsage.totalBytes,
            limitBytes: configuration.monthlyLimitBytes,
            alreadyDelivered: alertHistory.deliveredThresholds
        )
        guard let threshold = evaluation.thresholdToNotify else {
            return
        }

        do {
            try await notificationService.sendUsageAlert(
                threshold: threshold,
                usedBytes: cycleUsage.totalBytes,
                limitBytes: configuration.monthlyLimitBytes,
                cycleStart: cycleInterval.start
            )
            alertHistory.deliveredThresholds =
                evaluation.deliveredThresholds
            settingsStore.saveAlertHistory(alertHistory)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
