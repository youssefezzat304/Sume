import AppKit
import SwiftUI

struct MenuBarUsageLabel: View {
    @ObservedObject var viewModel: DashboardViewModel

    var body: some View {
        Label {
            if viewModel.persistenceError == nil {
                Text(title)
            } else {
                Text("Sume")
            }
        } icon: {
            Image(systemName: "network")
        }
    }

    private var title: String {
        let downloaded = UsageFormatting.bytes(
            viewModel.todaySummary.downloadedBytes
        )
        let uploaded = UsageFormatting.bytes(
            viewModel.todaySummary.uploadedBytes
        )
        return "↓\(downloaded) ↑\(uploaded)"
    }
}

struct MenuBarUsageView: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var viewModel: DashboardViewModel
    @ObservedObject var launchAtLoginController: LaunchAtLoginController
    @ObservedObject var usageLimitViewModel: UsageLimitViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today")
                        .font(.headline)
                    Text(viewModel.currentNetwork.identity.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                monitoringIndicator
            }

            HStack(spacing: 20) {
                usageValue(
                    title: "Downloaded",
                    systemImage: "arrow.down",
                    bytes: viewModel.todaySummary.downloadedBytes
                )
                usageValue(
                    title: "Uploaded",
                    systemImage: "arrow.up",
                    bytes: viewModel.todaySummary.uploadedBytes
                )
            }

            if usageLimitViewModel.configuration.isEnabled {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(
                        value: usageLimitViewModel.displayedProgress
                    )
                    Text(limitDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let persistenceError = viewModel.persistenceError {
                Label(
                    persistenceError,
                    systemImage: "externaldrive.badge.exclamationmark"
                )
                .font(.caption)
                .foregroundStyle(.red)
            }

            Divider()

            Toggle(
                "Launch at Login",
                isOn: Binding(
                    get: {
                        launchAtLoginController.isRequested
                    },
                    set: {
                        launchAtLoginController.setEnabled($0)
                    }
                )
            )
            .disabled(isLaunchAtLoginUnavailable)

            launchAtLoginDetail

            HStack {
                Button("Open Sume") {
                    openWindow(id: "dashboard")
                    NSApplication.shared.activate()
                }
                .keyboardShortcut("o")

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 300)
        .onAppear {
            launchAtLoginController.refresh()
            Task {
                viewModel.refreshNetworkIdentity()
                await viewModel.refreshUsage()
                await usageLimitViewModel.refresh()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: NSApplication.didBecomeActiveNotification
            )
        ) { _ in
            launchAtLoginController.refresh()
        }
    }

    private var monitoringIndicator: some View {
        Label {
            Text(monitoringTitle)
        } icon: {
            Image(systemName: monitoringSymbol)
        }
        .font(.caption)
        .foregroundStyle(monitoringColor)
    }

    private func usageValue(
        title: String,
        systemImage: String,
        bytes: Int64
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(UsageFormatting.bytes(bytes))
                .font(.title3.monospacedDigit().weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var launchAtLoginDetail: some View {
        switch launchAtLoginController.status {
        case .disabled:
            EmptyView()
        case .enabled:
            Text("Sume will start automatically after you sign in.")
                .font(.caption)
                .foregroundStyle(.secondary)
        case .requiresApproval:
            VStack(alignment: .leading, spacing: 6) {
                Text(
                    "macOS requires approval before Sume can start "
                        + "automatically."
                )
                .font(.caption)
                .foregroundStyle(.orange)
                Button("Open Login Items Settings") {
                    launchAtLoginController.openSystemSettings()
                }
                .font(.caption)
            }
        case .notFound:
            Text(
                "This copy is not registered yet. Turn on Launch at Login "
                    + "to ask macOS to register it."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        case .unavailable(let reason):
            Text(reason)
                .font(.caption)
                .foregroundStyle(.red)
        }

        if let error = launchAtLoginController.errorMessage {
            Text(error)
                .font(.caption)
                .foregroundStyle(.red)
        }
    }

    private var isLaunchAtLoginUnavailable: Bool {
        if case .unavailable = launchAtLoginController.status {
            return true
        }
        return false
    }

    private var limitDescription: String {
        let limit = UsageFormatting.bytes(
            usageLimitViewModel.configuration.monthlyLimitBytes
        )
        return "\(usageLimitViewModel.progressPercentage)% of \(limit) limit"
    }

    private var monitoringTitle: String {
        switch viewModel.monitoringState {
        case .starting:
            "Starting"
        case .active:
            "Monitoring"
        case .unavailable:
            "Unavailable"
        }
    }

    private var monitoringSymbol: String {
        switch viewModel.monitoringState {
        case .starting:
            "hourglass.circle.fill"
        case .active:
            "checkmark.circle.fill"
        case .unavailable:
            "xmark.octagon.fill"
        }
    }

    private var monitoringColor: Color {
        switch viewModel.monitoringState {
        case .starting:
            .orange
        case .active:
            .green
        case .unavailable:
            .red
        }
    }
}
