import Combine
import CoreLocation
import CoreWLAN
import Foundation
import Network

protocol WiFiSSIDProviding: Sendable {
    func currentSSID() -> String?
}

final class CoreWLANSSIDProvider: WiFiSSIDProviding, @unchecked Sendable {
    private let client = CWWiFiClient.shared()

    func currentSSID() -> String? {
        client.interface()?.ssid()
    }
}

@MainActor
final class NetworkIdentityService: NSObject, ObservableObject,
    CLLocationManagerDelegate
{
    @Published private(set) var activeNetwork: ActiveNetwork

    private let monitor: NWPathMonitor
    private let locationManager: CLLocationManager
    private let ssidProvider: any WiFiSSIDProviding
    private let resolver: NetworkIdentityResolver
    private let monitorQueue = DispatchQueue(
        label: "com.youssef.Sume.network-path"
    )
    private var reducer: NetworkTransitionReducer
    private var isStarted = false

    init(
        monitor: NWPathMonitor = NWPathMonitor(),
        locationManager: CLLocationManager = CLLocationManager(),
        ssidProvider: any WiFiSSIDProviding = CoreWLANSSIDProvider(),
        resolver: NetworkIdentityResolver = NetworkIdentityResolver(),
        now: Date = Date()
    ) {
        self.monitor = monitor
        self.locationManager = locationManager
        self.ssidProvider = ssidProvider
        self.resolver = resolver
        let reducer = NetworkTransitionReducer(now: now)
        self.reducer = reducer
        activeNetwork = reducer.current
        super.init()
        locationManager.delegate = self
    }

    func start() {
        guard !isStarted else {
            return
        }
        isStarted = true
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }

        let ssidProvider = self.ssidProvider
        let resolver = self.resolver
        monitor.pathUpdateHandler = { [weak self] path in
            let usesWiFi = path.usesInterfaceType(.wifi)
            let interface = Self.activeInterface(
                for: path,
                usesWiFi: usesWiFi
            )
            let snapshot = NetworkPathSnapshot(
                isConnected: path.status == .satisfied,
                usesWiFi: usesWiFi,
                usesEthernet: path.usesInterfaceType(.wiredEthernet),
                usesOtherInterface: path.status == .satisfied
                    && !usesWiFi
                    && !path.usesInterfaceType(.wiredEthernet),
                wifiSSID: usesWiFi ? ssidProvider.currentSSID() : nil
            )
            let identity = resolver.identity(for: snapshot)
            Task { @MainActor [weak self] in
                self?.receive(identity, interfaceName: interface?.name)
            }
        }
        monitor.start(queue: monitorQueue)
    }

    func locationManagerDidChangeAuthorization(
        _ manager: CLLocationManager
    ) {
        guard activeNetwork.identity.interfaceType == .wifi else {
            return
        }
        let snapshot = NetworkPathSnapshot(
            isConnected: true,
            usesWiFi: true,
            usesEthernet: false,
            usesOtherInterface: false,
            wifiSSID: ssidProvider.currentSSID()
        )
        receive(
            resolver.identity(for: snapshot),
            interfaceName: activeNetwork.interfaceName
        )
    }

    func stop() {
        guard isStarted else {
            return
        }
        monitor.cancel()
        isStarted = false
    }

    private func receive(
        _ identity: NetworkIdentity,
        interfaceName: String?
    ) {
        guard let network = reducer.update(
            to: identity,
            interfaceName: interfaceName,
            at: Date()
        ) else {
            return
        }
        activeNetwork = network
    }

    private nonisolated static func activeInterface(
        for path: NWPath,
        usesWiFi: Bool
    ) -> NWInterface? {
        if usesWiFi {
            return path.availableInterfaces.first { $0.type == .wifi }
        }
        if path.usesInterfaceType(.wiredEthernet) {
            return path.availableInterfaces.first {
                $0.type == .wiredEthernet
            }
        }
        return path.availableInterfaces.first {
            path.usesInterfaceType($0.type)
        }
    }
}
