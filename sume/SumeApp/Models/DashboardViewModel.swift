import Combine
import Foundation

@MainActor
final class DashboardViewModel: ObservableObject {
    @Published var selectedPeriod: UsagePeriod = .monthToDate {
        didSet {
            Task {
                await refreshUsage()
            }
        }
    }
    @Published private(set) var totalSummary: UsageSummary = .empty
    @Published private(set) var todaySummary: UsageSummary = .empty
    @Published private(set) var dailyUsage: [DailyUsagePoint] = []
    @Published private(set) var networkSummaries: [UsageSummary] = []
    @Published private(set) var currentNetwork: ActiveNetwork
    @Published private(set) var wifiNameAccessState: WiFiNameAccessState
    @Published private(set) var monitoringState: NetworkMonitoringState =
        .starting
    @Published private(set) var persistenceError: String?
    @Published private(set) var hasUsage = false

    private let store: any UsageStore
    private let aggregator: UsageAggregator
    private let dateRangeCalculator: DateRangeCalculator
    private let networkResolver: NetworkIdentityResolver
    private let networkService: NetworkIdentityService
    private let counterProvider: any NetworkInterfaceCounterProviding
    private let calendar: Calendar
    private let now: () -> Date
    private var usageTracker = NetworkUsageTracker()
    private var networkCancellable: AnyCancellable?
    private var wifiNameAccessCancellable: AnyCancellable?
    private var hasStarted = false

    init(
        store: any UsageStore,
        aggregator: UsageAggregator = UsageAggregator(),
        dateRangeCalculator: DateRangeCalculator = DateRangeCalculator(),
        networkResolver: NetworkIdentityResolver =
            NetworkIdentityResolver(),
        networkService: NetworkIdentityService =
            NetworkIdentityService(),
        counterProvider: any NetworkInterfaceCounterProviding =
            SystemNetworkInterfaceCounterProvider(),
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        self.store = store
        self.aggregator = aggregator
        self.dateRangeCalculator = dateRangeCalculator
        self.networkResolver = networkResolver
        self.networkService = networkService
        self.counterProvider = counterProvider
        self.calendar = calendar
        self.now = now
        currentNetwork = networkService.activeNetwork
        wifiNameAccessState = networkService.wifiNameAccessState
        networkCancellable = networkService.$activeNetwork.sink {
            [weak self] network in
            self?.currentNetwork = network
        }
        wifiNameAccessCancellable =
            networkService.$wifiNameAccessState.sink {
                [weak self] state in
                self?.wifiNameAccessState = state
            }
    }

    func start() async {
        guard !hasStarted else {
            return
        }
        hasStarted = true
        networkService.start()
        monitoringState = .active
        await refreshUsage()
    }

    func requestWiFiNameAccess() {
        networkService.requestWiFiNameAccess()
    }

    func refreshNetworkIdentity() {
        networkService.refreshWiFiIdentity()
    }

    func sampleUsage() async {
        let activeNetwork = currentNetwork
        guard let interfaceName = activeNetwork.interfaceName else {
            _ = usageTracker.observe(
                networkID: nil,
                counters: nil,
                timestamp: now()
            )
            monitoringState = .active
            return
        }

        let counters: NetworkInterfaceCounters
        do {
            guard let result = try counterProvider.counters(
                for: interfaceName
            ) else {
                monitoringState = .unavailable(
                    "The active interface counters are unavailable."
                )
                _ = usageTracker.observe(
                    networkID: nil,
                    counters: nil,
                    timestamp: now()
                )
                return
            }
            counters = result
        } catch {
            monitoringState = .unavailable(error.localizedDescription)
            return
        }

        let delta = usageTracker.observe(
            networkID: activeNetwork.identity.stableID,
            counters: counters,
            timestamp: now()
        )
        monitoringState = .active
        if let delta {
            do {
                try await store.add(delta, calendar: calendar)
                persistenceError = nil
            } catch {
                persistenceError = error.localizedDescription
            }
        }
    }

    func refreshUsage() async {
        do {
            let currentDate = now()
            let interval = dateRangeCalculator.range(
                for: selectedPeriod,
                now: currentDate,
                calendar: calendar
            )
            let records = try await store.fetchRecords(in: interval)
            let todayRecords: [UsageRecord]
            if selectedPeriod == .today {
                todayRecords = records
            } else {
                let todayInterval = dateRangeCalculator.range(
                    for: .today,
                    now: currentDate,
                    calendar: calendar
                )
                todayRecords = try await store.fetchRecords(
                    in: todayInterval
                )
            }
            persistenceError = nil
            refreshReport(with: records)
            todaySummary = aggregator.totalUsage(for: todayRecords)
        } catch {
            persistenceError = error.localizedDescription
            refreshReport(with: [])
            todaySummary = .empty
        }
    }

    func deleteAllUsageData() async {
        do {
            try await store.deleteAll()
            persistenceError = nil
            refreshReport(with: [])
            todaySummary = .empty
        } catch {
            persistenceError = error.localizedDescription
        }
    }

    private func refreshReport(with records: [UsageRecord]) {
        totalSummary = aggregator.totalUsage(for: records)
        dailyUsage = aggregator.groupByDay(records)
        hasUsage = !records.isEmpty

        let networkIdentities = Set(records.map(\.networkID)).map {
            networkResolver.identity(forStableID: $0)
        }
        networkSummaries = aggregator.groupByNetwork(
            records,
            identities: networkIdentities
        )
    }
}
