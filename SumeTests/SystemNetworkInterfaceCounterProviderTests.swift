import Testing
@testable import SumeApp

struct SystemNetworkInterfaceCounterProviderTests {
    @Test("The system provider reads the loopback interface")
    func readsSystemCounters() throws {
        let provider = SystemNetworkInterfaceCounterProvider()

        let result = try provider.counters(for: "lo0")
        let counters = try #require(result)

        #expect(counters.interfaceName == "lo0")
    }
}
