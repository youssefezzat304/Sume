import SwiftUI

struct DashboardView: View {
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var viewModel: DashboardViewModel
    @ObservedObject var launchAtLoginController: LaunchAtLoginController
    @ObservedObject var usageLimitViewModel: UsageLimitViewModel
    @State private var isConfirmingDeletion = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            monitoringNotice
            UsageLimitView(viewModel: usageLimitViewModel)
            if let persistenceError = viewModel.persistenceError {
                persistenceNotice(persistenceError)
            }
            dashboardContent
        }
        .padding(24)
        .frame(minWidth: 900, minHeight: 760)
        .onAppear {
            launchAtLoginController.refresh()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                launchAtLoginController.refresh()
                Task {
                    await viewModel.sampleUsage()
                    await viewModel.refreshUsage()
                    await usageLimitViewModel.refresh()
                }
            }
        }
        .confirmationDialog(
            "Delete all usage data?",
            isPresented: $isConfirmingDeletion
        ) {
            Button("Delete All Usage Data", role: .destructive) {
                Task {
                    await viewModel.deleteAllUsageData()
                    await usageLimitViewModel.refresh()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "This permanently removes all locally stored usage records."
            )
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sume")
                    .font(.largeTitle.bold())
                Text("Network interface usage by connected network")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            PeriodPicker(selection: $viewModel.selectedPeriod)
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
            .toggleStyle(.checkbox)
            .disabled(isLaunchAtLoginUnavailable)
            Button("Delete All Usage Data", role: .destructive) {
                isConfirmingDeletion = true
            }
            .disabled(!viewModel.hasUsage)
        }
    }

    private var monitoringNotice: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: monitoringSymbol)
                .foregroundStyle(monitoringColor)
                .font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                Text(monitoringTitle)
                    .font(.headline)
                Text(monitoringMessage)
                    .foregroundStyle(.secondary)
                Text(
                    "Totals include all traffic crossing the active interface, "
                        + "including local-network traffic and protocol overhead."
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                if isUsingUnnamedWiFi {
                    Divider()
                        .padding(.vertical, 2)
                    Text(wifiNameMessage)
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Button(wifiNameButtonTitle) {
                        viewModel.requestWiFiNameAccess()
                    }
                    .controlSize(.small)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(
                    "Current network: "
                        + viewModel.currentNetwork.identity.displayName
                )
                if let interfaceName =
                    viewModel.currentNetwork.interfaceName {
                    Text("Interface: \(interfaceName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .background(
            monitoringColor.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 10)
        )
    }

    @ViewBuilder
    private var dashboardContent: some View {
        if viewModel.persistenceError != nil {
            ContentUnavailableView(
                "Usage data unavailable",
                systemImage: "externaldrive.badge.exclamationmark",
                description: Text(
                    "Sume could not open its local usage database."
                )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.hasUsage {
            totals
            UsageChartView(points: viewModel.dailyUsage)
            NetworkUsageTable(rows: viewModel.networkSummaries)
        } else {
            ContentUnavailableView(
                "No network usage recorded yet",
                systemImage: "network",
                description: Text(
                    "Sume is monitoring from the menu bar. Use the network "
                        + "and actual interface traffic will appear after "
                        + "the first counter change."
                )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func persistenceNotice(_ message: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text("Persistence error")
                    .font(.headline)
                Text(message)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .foregroundStyle(.red)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }

    private var totals: some View {
        HStack(spacing: 12) {
            MetricCard(
                title: "Total Usage",
                value: UsageFormatting.bytes(viewModel.totalSummary.totalBytes),
                systemImage: "arrow.up.arrow.down"
            )
            MetricCard(
                title: "Downloaded",
                value: UsageFormatting.bytes(
                    viewModel.totalSummary.downloadedBytes
                ),
                systemImage: "arrow.down"
            )
            MetricCard(
                title: "Uploaded",
                value: UsageFormatting.bytes(
                    viewModel.totalSummary.uploadedBytes
                ),
                systemImage: "arrow.up"
            )
        }
    }

    private var monitoringTitle: String {
        switch viewModel.monitoringState {
        case .starting:
            "Starting interface monitoring"
        case .active:
            "Interface monitoring active"
        case .unavailable:
            "Interface monitoring unavailable"
        }
    }

    private var monitoringMessage: String {
        switch viewModel.monitoringState {
        case .starting:
            "Preparing the local network-interface counter."
        case .active:
            viewModel.currentNetwork.interfaceName == nil
                ? "Monitoring is running and waiting for an active network."
                : "Sume records actual counter changes while it is running, "
                    + "including when this window is closed."
        case .unavailable(let reason):
            reason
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

    private var isLaunchAtLoginUnavailable: Bool {
        if case .unavailable = launchAtLoginController.status {
            return true
        }
        return false
    }

    private var isUsingUnnamedWiFi: Bool {
        viewModel.currentNetwork.identity
            == NetworkIdentityResolver.wifi
    }

    private var wifiNameMessage: String {
        switch viewModel.wifiNameAccessState {
        case .notDetermined:
            "Allow Location access so Sume can separate usage by Wi-Fi "
                + "name, such as Home, eduroam, or an iPhone hotspot."
        case .authorized:
            "Usage is temporarily grouped under Unidentified Wi-Fi because "
                + "macOS has not provided the current name. Retry after "
                + "reconnecting to Wi-Fi."
        case .denied:
            "Enable Sume under System Settings → Privacy & Security → "
                + "Location Services, then retry."
        case .restricted:
            "Location access is restricted, so macOS cannot provide the "
                + "Wi-Fi name."
        }
    }

    private var wifiNameButtonTitle: String {
        viewModel.wifiNameAccessState == .notDetermined
            ? "Allow Wi-Fi Name Access"
            : "Retry Wi-Fi Name"
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        GroupBox {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title)
                        .foregroundStyle(.secondary)
                    Text(value)
                        .font(.title2.monospacedDigit().weight(.semibold))
                }
                Spacer()
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(.tint)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
    }
}

private struct NetworkUsageTable: View {
    let rows: [UsageSummary]

    var body: some View {
        GroupBox("Networks") {
            Table(rows) {
                TableColumn("Network") { row in
                    Text(row.displayName)
                }
                TableColumn("Download") { row in
                    byteText(row.downloadedBytes)
                }
                TableColumn("Upload") { row in
                    byteText(row.uploadedBytes)
                }
                TableColumn("Total") { row in
                    byteText(row.totalBytes)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func byteText(_ bytes: Int64) -> some View {
        Text(UsageFormatting.bytes(bytes))
            .monospacedDigit()
    }
}

#Preview {
    DashboardView(
        viewModel: DashboardViewModel(
            store: InMemoryUsageStore()
        ),
        launchAtLoginController: LaunchAtLoginController(
            service: PreviewLaunchAtLoginService()
        ),
        usageLimitViewModel: UsageLimitViewModel(
            store: InMemoryUsageStore()
        )
    )
}

@MainActor
private struct PreviewLaunchAtLoginService: LaunchAtLoginServicing {
    func currentStatus() -> LaunchAtLoginStatus {
        .disabled
    }

    func register() throws {}
    func unregister() throws {}
    func openSystemSettings() {}
}
