import Foundation
import UserNotifications

enum UsageNotificationAuthorization: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
}

@MainActor
protocol UsageNotificationProviding {
    func authorizationStatus() async -> UsageNotificationAuthorization
    func requestAuthorization() async throws -> Bool
    func sendUsageAlert(
        threshold: Int,
        usedBytes: Int64,
        limitBytes: Int64,
        cycleStart: Date
    ) async throws
}

@MainActor
struct SystemUsageNotificationService: UsageNotificationProviding {
    private let center = UNUserNotificationCenter.current()

    func authorizationStatus() async -> UsageNotificationAuthorization {
        let settings = await center.notificationSettings()
        return switch settings.authorizationStatus {
        case .notDetermined:
            .notDetermined
        case .denied:
            .denied
        case .authorized, .provisional, .ephemeral:
            .authorized
        @unknown default:
            .denied
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound])
    }

    func sendUsageAlert(
        threshold: Int,
        usedBytes: Int64,
        limitBytes: Int64,
        cycleStart: Date
    ) async throws {
        let content = UNMutableNotificationContent()
        content.title = "Sume data limit"
        content.body = "You have used \(threshold)% of your "
            + "\(UsageFormatting.bytes(limitBytes)) monthly limit "
            + "(\(UsageFormatting.bytes(usedBytes)) recorded)."
        content.sound = .default

        let identifier = "usage-limit-\(Int(cycleStart.timeIntervalSince1970))"
            + "-\(threshold)"
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: nil
        )
        try await center.add(request)
    }
}

@MainActor
struct DisabledUsageNotificationService: UsageNotificationProviding {
    func authorizationStatus() async -> UsageNotificationAuthorization {
        .denied
    }

    func requestAuthorization() async throws -> Bool {
        false
    }

    func sendUsageAlert(
        threshold: Int,
        usedBytes: Int64,
        limitBytes: Int64,
        cycleStart: Date
    ) async throws {}
}
