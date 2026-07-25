import SwiftUI

struct UsageLimitView: View {
    @ObservedObject var viewModel: UsageLimitViewModel

    var body: some View {
        GroupBox("Data Limit & Billing Cycle") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 16) {
                    Toggle(
                        "Monthly Data Limit",
                        isOn: Binding(
                            get: {
                                viewModel.configuration.isEnabled
                            },
                            set: {
                                viewModel.setEnabled($0)
                            }
                        )
                    )
                    .toggleStyle(.checkbox)

                    TextField(
                        "Limit",
                        value: Binding(
                            get: {
                                viewModel.configuration.limitGigabytes
                            },
                            set: {
                                viewModel.setLimitGigabytes($0)
                            }
                        ),
                        format: .number
                    )
                    .frame(width: 72)
                    .disabled(!viewModel.configuration.isEnabled)

                    Text("GB")
                        .foregroundStyle(.secondary)

                    Picker(
                        "Renews on day",
                        selection: Binding(
                            get: {
                                viewModel.configuration.renewalDay
                            },
                            set: {
                                viewModel.setRenewalDay($0)
                            }
                        )
                    ) {
                        ForEach(1...31, id: \.self) { day in
                            Text("\(day)").tag(day)
                        }
                    }
                    .frame(width: 150)
                    .disabled(!viewModel.configuration.isEnabled)

                    Toggle(
                        "Usage Alerts",
                        isOn: Binding(
                            get: {
                                viewModel.configuration.alertsEnabled
                            },
                            set: { enabled in
                                Task {
                                    await viewModel.setAlertsEnabled(enabled)
                                }
                            }
                        )
                    )
                    .toggleStyle(.checkbox)
                    .disabled(!viewModel.configuration.isEnabled)

                    Spacer()
                }

                if viewModel.configuration.isEnabled {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            ProgressView(
                                value: viewModel.displayedProgress
                            )
                            .frame(maxWidth: 360)
                            Text(progressDescription)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 3) {
                            Text(cycleDescription)
                                .font(.caption)
                            Text("Alerts at 50%, 80%, and 100%")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let message = statusMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(statusColor)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var progressDescription: String {
        let used = UsageFormatting.bytes(
            viewModel.cycleUsage.totalBytes
        )
        let limit = UsageFormatting.bytes(
            viewModel.configuration.monthlyLimitBytes
        )
        return "\(used) of \(limit) — \(viewModel.progressPercentage)%"
    }

    private var cycleDescription: String {
        let end = viewModel.cycleInterval.end.addingTimeInterval(-1)
        return viewModel.cycleInterval.start.formatted(
            date: .abbreviated,
            time: .omitted
        ) + " – " + end.formatted(date: .abbreviated, time: .omitted)
    }

    private var statusMessage: String? {
        if let error = viewModel.errorMessage {
            return error
        }
        if viewModel.configuration.alertsEnabled,
           viewModel.notificationAuthorization == .denied {
            return "Notifications are disabled in macOS System Settings."
        }
        return nil
    }

    private var statusColor: Color {
        viewModel.errorMessage == nil ? .orange : .red
    }
}
