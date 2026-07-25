import SwiftUI

@main
@MainActor
struct SumeApp: App {
    @StateObject private var runtime: AppRuntime

    init() {
        let runtime = AppRuntime.production()
        _runtime = StateObject(wrappedValue: runtime)
        runtime.start()
    }

    var body: some Scene {
        WindowGroup("Sume", id: "dashboard") {
            DashboardView(
                viewModel: runtime.dashboardViewModel,
                launchAtLoginController:
                    runtime.launchAtLoginController,
                usageLimitViewModel: runtime.usageLimitViewModel
            )
        }
        .defaultSize(width: 1_000, height: 850)

        MenuBarExtra {
            MenuBarUsageView(
                viewModel: runtime.dashboardViewModel,
                launchAtLoginController:
                    runtime.launchAtLoginController,
                usageLimitViewModel: runtime.usageLimitViewModel
            )
        } label: {
            MenuBarUsageLabel(
                viewModel: runtime.dashboardViewModel
            )
        }
        .menuBarExtraStyle(.window)
    }
}
