import Foundation

enum InterfaceType: String, Codable, CaseIterable, Sendable {
    case wifi
    case ethernet
    case wired
    case other
    case unknown
}

struct NetworkIdentity: Identifiable, Codable, Hashable, Sendable {
    let stableID: String
    let displayName: String
    let interfaceType: InterfaceType

    var id: String { stableID }
}
