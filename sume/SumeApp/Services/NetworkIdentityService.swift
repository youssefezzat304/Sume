import Combine
import CoreLocation
import CoreWLAN
import Foundation
import Network

protocol WiFiSSIDProviding: Sendable {
    func currentSSID(interfaceName: String?) -> String?
}

final class CoreWLANSSIDProvider: WiFiSSIDProviding, @unchecked Sendable {
    private let client = CWWiFiClient.shared()

    func currentSSID(interfaceName: String?) -> String? {
        if
            let interfaceName,
            let ssid = client.interface(withName: interfaceName)?.ssid()
        {
            return ssid
        }
        if let ssid = client.interface()?.ssid() {
            return ssid
        }
        return client.interfaces()?.lazy.compactMap { $0.ssid() }.first
    }
}

enum WiFiNameAccessState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted

    init(authorizationStatus: CLAuthorizationStatus) {
        switch authorizationStatus {
        case .notDetermined:
            self = .notDetermined
        case .authorizedAlways, .authorizedWhenInUse:
            self = .authorized
        case .denied:
            self = .denied
        case .restricted:
            self = .restricted
        @unknown default:
            self = .restricted
        }
    }
}

@MainActor
final class NetworkIdentityService: NSObject, ObservableObject,
    CLLocationManagerDelegate
{
    @Published private(set) var activeNetwork: ActiveNetwork
    @Published private(set) var wifiNameAccessState: WiFiNameAccessState

    private let monitor: NWPathMonitor
    private let locationManager: CLLocationManager
    private let ssidProvider: any WiFiSSIDProviding
    private let resolver: NetworkIdentityResolver
    private let monitorQueue = DispatchQueue(
        label: "com.youssef.Sume.network-path"
    )
    private var reducer: NetworkTransitionReducer
    private var isStarted = false
    private var isRefreshingLocation = false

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
        wifiNameAccessState = WiFiNameAccessState(
            authorizationStatus: locationManager.authorizationStatus
        )
        super.init()
        locationManager.delegate = self
    }

    func start() {
        guard !isStarted else {
            return
        }
        isStarted = true

        let ssidProvider = self.ssidProvider
        let resolver = self.resolver
        monitor.pathUpdateHandler = { [weak self] path in
            let usesWiFi = path.usesInterfaceType(.wifi)
            let interface = Self.activeInterface(
                for: path,
                usesWiFi: usesWiFi
            )
            Task { @MainActor [weak self] in
                let snapshot = NetworkPathSnapshot(
                    isConnected: path.status == .satisfied,
                    usesWiFi: usesWiFi,
                    usesEthernet: path.usesInterfaceType(.wiredEthernet),
                    usesOtherInterface: path.status == .satisfied
                        && !usesWiFi
                        && !path.usesInterfaceType(.wiredEthernet),
                    wifiSSID: usesWiFi
                        ? ssidProvider.currentSSID(
                            interfaceName: interface?.name
                        )
                        : nil
                )
                let identity = resolver.identity(for: snapshot)
                self?.receive(identity, interfaceName: interface?.name)
            }
        }
        monitor.start(queue: monitorQueue)
    }

    func requestWiFiNameAccess() {
        wifiNameAccessState = WiFiNameAccessState(
            authorizationStatus: locationManager.authorizationStatus
        )
        if wifiNameAccessState == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if wifiNameAccessState == .authorized {
            requestLocationRefresh()
        } else {
            refreshWiFiIdentity()
        }
    }

    func refreshWiFiIdentity() {
        wifiNameAccessState = WiFiNameAccessState(
            authorizationStatus: locationManager.authorizationStatus
        )
        guard activeNetwork.identity.interfaceType == .wifi else {
            return
        }
        let snapshot = NetworkPathSnapshot(
            isConnected: true,
            usesWiFi: true,
            usesEthernet: false,
            usesOtherInterface: false,
            wifiSSID: ssidProvider.currentSSID(
                interfaceName: activeNetwork.interfaceName
            )
        )
        receive(
            resolver.identity(for: snapshot),
            interfaceName: activeNetwork.interfaceName
        )
    }

    func locationManagerDidChangeAuthorization(
        _ manager: CLLocationManager
    ) {
        wifiNameAccessState = WiFiNameAccessState(
            authorizationStatus: manager.authorizationStatus
        )
        if wifiNameAccessState == .authorized {
            requestLocationRefresh()
        } else {
            refreshWiFiIdentity()
        }
    }

    func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        isRefreshingLocation = false
        refreshWiFiIdentity()
    }

    func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: any Error
    ) {
        isRefreshingLocation = false
        refreshWiFiIdentity()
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

    private func requestLocationRefresh() {
        guard !isRefreshingLocation else {
            return
        }
        isRefreshingLocation = true
        locationManager.requestLocation()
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
