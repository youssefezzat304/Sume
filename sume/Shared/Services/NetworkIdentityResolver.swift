import Foundation

struct NetworkPathSnapshot: Equatable, Sendable {
    let isConnected: Bool
    let usesWiFi: Bool
    let usesEthernet: Bool
    let usesOtherInterface: Bool
    let wifiSSID: String?
}

struct NetworkIdentityResolver: Sendable {
    func identity(for snapshot: NetworkPathSnapshot) -> NetworkIdentity {
        guard snapshot.isConnected else {
            return Self.offline
        }

        if snapshot.usesWiFi {
            guard
                let ssid = snapshot.wifiSSID?
                    .trimmingCharacters(in: .whitespacesAndNewlines),
                !ssid.isEmpty
            else {
                return Self.wifi
            }
            return NetworkIdentity(
                stableID: "wifi:\(ssid)",
                displayName: ssid,
                interfaceType: .wifi
            )
        }

        if snapshot.usesEthernet {
            return Self.ethernet
        }

        return Self.other
    }

    func identity(forStableID stableID: String) -> NetworkIdentity {
        if stableID.hasPrefix("wifi:") {
            let name = String(stableID.dropFirst("wifi:".count))
            return NetworkIdentity(
                stableID: stableID,
                displayName: name.isEmpty
                    ? Self.wifi.displayName
                    : name,
                interfaceType: .wifi
            )
        }

        switch stableID {
        case Self.wifi.stableID:
            return Self.wifi
        case Self.ethernet.stableID:
            return Self.ethernet
        case Self.other.stableID:
            return Self.other
        case Self.offline.stableID:
            return Self.offline
        default:
            return NetworkIdentity(
                stableID: stableID,
                displayName: stableID,
                interfaceType: .unknown
            )
        }
    }

    static let wifi = NetworkIdentity(
        stableID: "wifi",
        displayName: "Unidentified Wi-Fi",
        interfaceType: .wifi
    )
    static let ethernet = NetworkIdentity(
        stableID: "ethernet",
        displayName: "Ethernet",
        interfaceType: .ethernet
    )
    static let other = NetworkIdentity(
        stableID: "other",
        displayName: "Other Network",
        interfaceType: .other
    )
    static let offline = NetworkIdentity(
        stableID: "offline",
        displayName: "Offline",
        interfaceType: .unknown
    )
}

struct NetworkTransitionReducer: Sendable {
    private(set) var current: ActiveNetwork

    init(
        initialIdentity: NetworkIdentity = NetworkIdentityResolver.offline,
        initialInterfaceName: String? = nil,
        now: Date = Date()
    ) {
        current = ActiveNetwork(
            identity: initialIdentity,
            interfaceName: initialInterfaceName,
            connectedAt: now
        )
    }

    mutating func update(
        to identity: NetworkIdentity,
        interfaceName: String? = nil,
        at date: Date
    ) -> ActiveNetwork? {
        guard
            current.identity != identity
                || current.interfaceName != interfaceName
        else {
            return nil
        }
        current = ActiveNetwork(
            identity: identity,
            interfaceName: interfaceName,
            connectedAt: date
        )
        return current
    }
}
