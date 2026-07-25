import Foundation
import Testing
@testable import SumeApp

@MainActor
struct LaunchAtLoginControllerTests {
    @Test("Enabling launch at login registers the main app")
    func enable() {
        let service = StubLaunchAtLoginService(status: .disabled)
        let controller = LaunchAtLoginController(service: service)

        controller.setEnabled(true)

        #expect(service.registerCallCount == 1)
        #expect(controller.status == .enabled)
        #expect(controller.isRequested)
        #expect(controller.errorMessage == nil)
    }

    @Test("Disabling launch at login unregisters the main app")
    func disable() {
        let service = StubLaunchAtLoginService(status: .enabled)
        let controller = LaunchAtLoginController(service: service)

        controller.setEnabled(false)

        #expect(service.unregisterCallCount == 1)
        #expect(controller.status == .disabled)
        #expect(!controller.isRequested)
    }

    @Test("Approval-required registration remains requested")
    func requiresApproval() {
        let service = StubLaunchAtLoginService(
            status: .requiresApproval
        )
        let controller = LaunchAtLoginController(service: service)

        #expect(controller.isRequested)
    }

    @Test("A missing registration can be retried")
    func notFoundCanRetry() {
        let service = StubLaunchAtLoginService(status: .notFound)
        let controller = LaunchAtLoginController(service: service)

        controller.setEnabled(true)

        #expect(service.registerCallCount == 1)
        #expect(controller.status == .enabled)
        #expect(controller.isRequested)
    }

    @Test("Registration errors are visible and preserve actual status")
    func registrationError() {
        let service = StubLaunchAtLoginService(
            status: .disabled,
            registrationError: StubLaunchAtLoginError.denied
        )
        let controller = LaunchAtLoginController(service: service)

        controller.setEnabled(true)

        #expect(controller.status == .disabled)
        #expect(controller.errorMessage == "Registration denied.")
    }
}

@MainActor
private final class StubLaunchAtLoginService:
    LaunchAtLoginServicing
{
    private(set) var status: LaunchAtLoginStatus
    private(set) var registerCallCount = 0
    private(set) var unregisterCallCount = 0
    private let registrationError: (any Error)?

    init(
        status: LaunchAtLoginStatus,
        registrationError: (any Error)? = nil
    ) {
        self.status = status
        self.registrationError = registrationError
    }

    func currentStatus() -> LaunchAtLoginStatus {
        status
    }

    func register() throws {
        registerCallCount += 1
        if let registrationError {
            throw registrationError
        }
        status = .enabled
    }

    func unregister() throws {
        unregisterCallCount += 1
        status = .disabled
    }

    func openSystemSettings() {}
}

private enum StubLaunchAtLoginError: LocalizedError {
    case denied

    var errorDescription: String? {
        "Registration denied."
    }
}
