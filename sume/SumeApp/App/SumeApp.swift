import SwiftUI

@main
struct SumeApp: App {
    @StateObject private var viewModel: DashboardViewModel

    init() {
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
        _viewModel = StateObject(
            wrappedValue: DashboardViewModel(store: store)
        )
    }

    var body: some Scene {
        WindowGroup {
            DashboardView(viewModel: viewModel)
        }
        .defaultSize(width: 1_000, height: 700)
    }
}
