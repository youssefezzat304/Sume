import Foundation

struct ActiveNetwork: Equatable, Sendable {
    let identity: NetworkIdentity
    let interfaceName: String?
    let connectedAt: Date

    init(
        identity: NetworkIdentity,
        interfaceName: String? = nil,
        connectedAt: Date
    ) {
        self.identity = identity
        self.interfaceName = interfaceName
        self.connectedAt = connectedAt
    }
}
