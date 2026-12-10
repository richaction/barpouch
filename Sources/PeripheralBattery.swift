import Foundation
import IOKit
import IOKit.ps

struct PeripheralBattery: Equatable {
    enum Kind: Int {
        case keyboard
        case mouse
    }

    let kind: Kind
    let name: String
    let percent: Int
    let isCharging: Bool?

    private typealias CopyPowerSourcesByType = @convention(c) (Int32) -> Unmanaged<CFTypeRef>?

    private static let copyAccessoryPowerSources: CopyPowerSourcesByType? = {
        // The accessory selector used by macOS's pmset is outside the public SDK.
        // Resolve it at runtime so older or newer systems can use the registry fallback.
        let defaultSymbolScope = UnsafeMutableRawPointer(bitPattern: -2)
        guard let symbol = dlsym(defaultSymbolScope, "IOPSCopyPowerSourcesByType") else { return nil }
        return unsafeBitCast(symbol, to: CopyPowerSourcesByType.self)
    }()

    static func readConnected() -> [Self] {
        // Newer Magic accessories share a vendor-defined HID service. Older models
        // expose their battery through separate keyboard and mouse services.
        let serviceClasses: [(name: String, kind: Kind?)] = [
            ("AppleDeviceManagementHIDEventService", nil),
            ("AppleBluetoothHIDKeyboard", .keyboard),
            ("BNBMouseDevice", .mouse)
        ]

        let powerSources = readAccessoryPowerSources()
        var readingsByID: [Int: Self] = [:]
        var unidentifiedReadings: [Self] = []
        for (id, reading) in powerSources {
            guard let id else {
                unidentifiedReadings.append(reading)
                continue
            }
            // The Bluetooth and USB entries can share an ID during a charging handoff.
            if let previous = readingsByID[id] {
                let confirmsCharging = reading.isCharging == true && previous.isCharging != true
                let fillsMissingStatus = previous.isCharging == nil && reading.isCharging != nil
                guard confirmsCharging || fillsMissingStatus else { continue }
            }
            readingsByID[id] = reading
        }

        let registryReadings = serviceClasses.flatMap { readServiceClass($0.name, kind: $0.kind) }
        var accountedFor = powerSources.map(\.reading.name)
        let fallbackReadings = registryReadings.filter { reading in
            guard let match = accountedFor.firstIndex(of: reading.name) else { return true }
            accountedFor.remove(at: match)
            return false
        }
        return (Array(readingsByID.values) + unidentifiedReadings + fallbackReadings).sorted {
            if $0.kind != $1.kind { return $0.kind.rawValue < $1.kind.rawValue }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    private static func readAccessoryPowerSources() -> [(id: Int?, reading: Self)] {
        let accessorySourceType: Int32 = 4
        guard let snapshot = copyAccessoryPowerSources?(accessorySourceType)?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else { return [] }

        return sources.compactMap { source in
            guard let details = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
                  details[kIOPSIsPresentKey] as? Bool == true,
                  let name = details[kIOPSNameKey] as? String,
                  let current = details[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = details[kIOPSMaxCapacityKey] as? Int,
                  maximum > 0, (0...maximum).contains(current) else { return nil }
            let kind: Kind
            switch details["Accessory Category"] as? String {
            case "Keyboard": kind = .keyboard
            case "Mouse": kind = .mouse
            default: return nil
            }
            let percent = Int((Double(current) / Double(maximum) * 100).rounded())
            let reading = Self(kind: kind, name: name, percent: percent, isCharging: details[kIOPSIsChargingKey] as? Bool)
            return (details[kIOPSPowerSourceIDKey] as? Int, reading)
        }
    }

    private static func readServiceClass(_ serviceClass: String, kind knownKind: Kind?) -> [Self] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(serviceClass), &iterator)
            == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var readings: [Self] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            let name = IORegistryEntryCreateCFProperty(service, "Product" as CFString, nil, 0)?
                .takeRetainedValue() as? String
            let percent = IORegistryEntryCreateCFProperty(service, "BatteryPercent" as CFString, nil, 0)?
                .takeRetainedValue() as? Int
            guard let name, let percent, (0...100).contains(percent),
                  let kind = knownKind ?? kind(forProduct: name) else { continue }
            readings.append(Self(kind: kind, name: name, percent: percent, isCharging: nil))
        }
        return readings
    }

    private static func kind(forProduct name: String) -> Kind? {
        if name.localizedCaseInsensitiveContains("keyboard") { return .keyboard }
        if name.localizedCaseInsensitiveContains("mouse") { return .mouse }
        return nil
    }
}
