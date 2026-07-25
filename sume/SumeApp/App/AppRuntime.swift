import Combine
import Foundation

@MainActor
final class AppRuntime: ObservableObject {
    let dashboardViewModel: DashboardViewModel
    let launchAtLoginController: LaunchAtLoginController

    private var monitoringTask: Task<Void, Never>?

    init(
        dashboardViewModel: DashboardViewModel,
        launchAtLoginController: LaunchAtLoginController =
            LaunchAtLoginController()
    ) {
        self.dashboardViewModel = dashboardViewModel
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

        return AppRuntime(
            dashboardViewModel: DashboardViewModel(store: store)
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
            await dashboardViewModel.runRefreshLoop()
        }
    }

    func stop() {
        monitoringTask?.cancel()
        monitoringTask = nil
    }
}
