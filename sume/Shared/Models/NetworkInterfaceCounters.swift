import Foundation

struct NetworkInterfaceCounters: Equatable, Sendable {
    let interfaceName: String
    let receivedBytes: UInt64
    let sentBytes: UInt64
}

enum NetworkMonitoringState: Equatable, Sendable {
    case starting
    case active
    case unavailable(String)
}
