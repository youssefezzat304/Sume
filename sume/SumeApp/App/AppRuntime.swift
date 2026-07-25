import Combine
import Foundation

@MainActor
final class AppRuntime: ObservableObject {
    let dashboardViewModel: DashboardViewModel
    let launchAtLoginController: LaunchAtLoginController
    let usageLimitViewModel: UsageLimitViewModel

    private var monitoringTask: Task<Void, Never>?

    init(
        dashboardViewModel: DashboardViewModel,
        usageLimitViewModel: UsageLimitViewModel,
        launchAtLoginController: LaunchAtLoginController =
            LaunchAtLoginController()
    ) {
        self.dashboardViewModel = dashboardViewModel
        self.usageLimitViewModel = usageLimitViewModel
        self.launchAtLoginController = launchAtLoginController
    }

    static func production() -> AppRuntime {
        let store: any UsageStore
        do {
            store = try SQLiteUsageStore(
                databaseURL: ApplicationStorage.databaseURL()
            )
        } catch {
            let storeError = error as? UsageStoreError
                ?? .openFailed(error.localizedDescription)
            store = UnavailableUsageStore(error: storeError)
        }

        let usageLimitViewModel = UsageLimitViewModel(
            store: store,
            settingsStore: UserDefaultsUsageLimitSettingsStore(),
            notificationService: SystemUsageNotificationService()
        )
        return AppRuntime(
            dashboardViewModel: DashboardViewModel(store: store),
            usageLimitViewModel: usageLimitViewModel
        )
    }

    func start() {
        guard monitoringTask == nil else {
            return
        }
        monitoringTask = Task { [weak self] in
            guard let self else {
                return
            }
            await dashboardViewModel.start()
            await usageLimitViewModel.start()
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(5))
                } catch {
                    return
                }
                dashboardViewModel.refreshNetworkIdentity()
                await dashboardViewModel.sampleUsage()
                await dashboardViewModel.refreshUsage()
                await usageLimitViewModel.refresh()
            }
        }
    }

    func stop() {
        monitoringTask?.cancel()
        monitoringTask = nil
    }
}
