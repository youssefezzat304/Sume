import Darwin
import Foundation

protocol NetworkInterfaceCounterProviding: Sendable {
    func counters(
        for interfaceName: String
    ) throws -> NetworkInterfaceCounters?
}

struct SystemNetworkInterfaceCounterProvider:
    NetworkInterfaceCounterProviding
{
    func counters(
        for interfaceName: String
    ) throws -> NetworkInterfaceCounters? {
        try allCounters()[interfaceName]
    }

    private func allCounters() throws -> [String: NetworkInterfaceCounters] {
        var managementInformationBase: [Int32] = [
            CTL_NET,
            PF_ROUTE,
            0,
            0,
            NET_RT_IFLIST2,
            0,
        ]
        var requiredSize = 0
        guard sysctl(
            &managementInformationBase,
            UInt32(managementInformationBase.count),
            nil,
            &requiredSize,
            nil,
            0
        ) == 0 else {
            throw NetworkCounterError.systemCallFailed(
                String(cString: strerror(errno))
            )
        }

        var bytes = [UInt8](repeating: 0, count: requiredSize)
        guard sysctl(
            &managementInformationBase,
            UInt32(managementInformationBase.count),
            &bytes,
            &requiredSize,
            nil,
            0
        ) == 0 else {
            throw NetworkCounterError.systemCallFailed(
                String(cString: strerror(errno))
            )
        }

        return bytes.withUnsafeBytes { rawBuffer in
            var results: [String: NetworkInterfaceCounters] = [:]
            var offset = 0

            while offset + MemoryLayout<UInt16>.size <= requiredSize {
                let messageLength = Int(
                    rawBuffer.loadUnaligned(
                        fromByteOffset: offset,
                        as: UInt16.self
                    )
                )
                guard
                    messageLength > 0,
                    offset + messageLength <= requiredSize
                else {
                    break
                }

                let messageType = rawBuffer[offset + 3]
                if messageType == UInt8(RTM_IFINFO2),
                   messageLength >= MemoryLayout<if_msghdr2>.size {
                    let message = rawBuffer.loadUnaligned(
                        fromByteOffset: offset,
                        as: if_msghdr2.self
                    )
                    if let name = Self.interfaceName(
                        for: UInt32(message.ifm_index)
                    ) {
                        results[name] = NetworkInterfaceCounters(
                            interfaceName: name,
                            receivedBytes: message.ifm_data.ifi_ibytes,
                            sentBytes: message.ifm_data.ifi_obytes
                        )
                    }
                }
                offset += messageLength
            }
            return results
        }
    }

    private static func interfaceName(for index: UInt32) -> String? {
        var name = [CChar](
            repeating: 0,
            count: Int(IF_NAMESIZE)
        )
        guard if_indextoname(index, &name) != nil else {
            return nil
        }
        let terminator = name.firstIndex(of: 0) ?? name.endIndex
        let utf8 = name[..<terminator].map(UInt8.init(bitPattern:))
        return String(decoding: utf8, as: UTF8.self)
    }
}

private enum NetworkCounterError: LocalizedError {
    case systemCallFailed(String)

    var errorDescription: String? {
        switch self {
        case .systemCallFailed(let message):
            "Could not read network-interface counters: \(message)"
        }
    }
}
