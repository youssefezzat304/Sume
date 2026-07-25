import CoreLocation
import Foundation
import Testing
@testable import SumeApp

struct NetworkIdentityResolverTests {
    private let resolver = NetworkIdentityResolver()

    @Test("Wi-Fi uses its SSID when available")
    func wifiWithSSID() {
        let identity = resolver.identity(
            for: snapshot(wifi: true, ssid: "eduroam")
        )

        #expect(identity.displayName == "eduroam")
        #expect(identity.stableID == "wifi:eduroam")
        #expect(identity.interfaceType == .wifi)
    }

    @Test("Different Wi-Fi names produce distinct stable identities")
    func distinctWiFiConnections() {
        let names = ["Home", "eduroam", "Youssef’s iPhone"]
        let identities = names.map { name in
            resolver.identity(
                for: snapshot(wifi: true, ssid: name)
            )
        }

        #expect(identities.map(\.displayName) == names)
        #expect(Set(identities.map(\.stableID)).count == 3)
    }

    @Test("Location authorization maps to Wi-Fi name access")
    func wifiNameAuthorization() {
        #expect(
            WiFiNameAccessState(
                authorizationStatus: .notDetermined
            ) == .notDetermined
        )
        #expect(
            WiFiNameAccessState(
                authorizationStatus: .authorizedAlways
            ) == .authorized
        )
        #expect(
            WiFiNameAccessState(
                authorizationStatus: .denied
            ) == .denied
        )
        #expect(
            WiFiNameAccessState(
                authorizationStatus: .restricted
            ) == .restricted
        )
    }

    @Test("Wi-Fi has a safe fallback when SSID is unavailable")
    func wifiWithoutSSID() {
        let identity = resolver.identity(
            for: snapshot(wifi: true, ssid: nil)
        )

        #expect(identity == NetworkIdentityResolver.wifi)
        #expect(identity.displayName == "Unidentified Wi-Fi")
    }

    @Test("Ethernet is detected separately")
    func ethernet() {
        let identity = resolver.identity(
            for: snapshot(ethernet: true)
        )

        #expect(identity == NetworkIdentityResolver.ethernet)
    }

    @Test("Other connected interfaces use an explicit fallback")
    func otherInterface() {
        let identity = resolver.identity(
            for: snapshot(other: true)
        )

        #expect(identity == NetworkIdentityResolver.other)
    }

    @Test("Unsatisfied paths are offline")
    func offline() {
        let identity = resolver.identity(
            for: snapshot(connected: false)
        )

        #expect(identity == NetworkIdentityResolver.offline)
    }

    @Test("Transitions publish only when identity changes")
    func transitions() {
        let start = Date(timeIntervalSince1970: 100)
        var reducer = NetworkTransitionReducer(now: start)
        let wifi = resolver.identity(
            for: snapshot(wifi: true, ssid: "Home")
        )

        let first = reducer.update(to: wifi, at: start.addingTimeInterval(1))
        let duplicate = reducer.update(
            to: wifi,
            at: start.addingTimeInterval(2)
        )
        let offline = reducer.update(
            to: NetworkIdentityResolver.offline,
            at: start.addingTimeInterval(3)
        )

        #expect(first?.identity == wifi)
        #expect(duplicate == nil)
        #expect(offline?.identity == NetworkIdentityResolver.offline)
    }

    private func snapshot(
        connected: Bool = true,
        wifi: Bool = false,
        ethernet: Bool = false,
        other: Bool = false,
        ssid: String? = nil
    ) -> NetworkPathSnapshot {
        NetworkPathSnapshot(
            isConnected: connected,
            usesWiFi: wifi,
            usesEthernet: ethernet,
            usesOtherInterface: other,
            wifiSSID: ssid
        )
    }
}
