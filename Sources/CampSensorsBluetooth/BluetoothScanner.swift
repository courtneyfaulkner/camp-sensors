import CampSensorsCore
import CoreBluetooth
import Foundation

extension BluetoothAvailability {
  init(_ state: CBManagerState) {
    switch state {
    case .poweredOn:
      self = .ready
    case .unauthorized:
      self = .unauthorized
    case .poweredOff:
      self = .poweredOff
    case .unsupported:
      self = .unsupported
    case .unknown, .resetting:
      self = .starting
    @unknown default:
      self = .starting
    }
  }
}

/// Hears broadcasts. It never connects to a peripheral.
public final class BluetoothScanner: @unchecked Sendable {
  public let events: AsyncStream<ScannerEvent>
  private let continuation: AsyncStream<ScannerEvent>.Continuation
  private let queue = DispatchQueue(label: "com.camp-sensors.bluetooth")
  private let delegate: Delegate
  private var manager: CBCentralManager?

  public init() {
    let (stream, continuation) = AsyncStream<ScannerEvent>.makeStream()
    self.events = stream
    self.continuation = continuation
    let delegate = Delegate(continuation: continuation)
    self.delegate = delegate
    queue.sync {
      let manager = CBCentralManager(delegate: delegate, queue: queue)
      delegate.manager = manager
      self.manager = manager
    }
  }

  public func start() {
    queue.async { [delegate] in
      delegate.startScanningIfReady()
    }
  }

  public func stop() {
    queue.async { [delegate] in
      delegate.stopScanning()
    }
  }

  public func restart() {
    queue.async { [delegate] in
      delegate.stopScanning()
      delegate.startScanningIfReady()
    }
  }

  deinit {
    continuation.finish()
  }
}

private final class Delegate: NSObject, CBCentralManagerDelegate, @unchecked Sendable {
  let continuation: AsyncStream<ScannerEvent>.Continuation
  weak var manager: CBCentralManager?

  init(continuation: AsyncStream<ScannerEvent>.Continuation) {
    self.continuation = continuation
  }

  func startScanningIfReady() {
    guard let manager, manager.state == .poweredOn else { return }
    manager.scanForPeripherals(
      withServices: nil,
      options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
    )
  }

  func stopScanning() {
    manager?.stopScan()
  }

  func centralManagerDidUpdateState(_ central: CBCentralManager) {
    continuation.yield(.availability(BluetoothAvailability(central.state)))
    if central.state == .poweredOn {
      startScanningIfReady()
    } else {
      central.stopScan()
    }
  }

  // swift-format-ignore: AlwaysUseLowerCamelCase
  // The delegate method's parameter name is fixed by CoreBluetooth.
  func centralManager(
    _ central: CBCentralManager,
    didDiscover peripheral: CBPeripheral,
    advertisementData: [String: Any],
    rssi RSSI: NSNumber
  ) {
    var serviceData: [String: Data] = [:]
    if let raw = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] {
      for (uuid, data) in raw {
        serviceData[uuid.uuidString.uppercased()] = data
      }
    }
    let advertisement = Advertisement(
      peripheralID: peripheral.identifier,
      manufacturerData: advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
      serviceData: serviceData,
      rssi: RSSI.intValue,
      timestamp: Date()
    )
    continuation.yield(.advertisement(advertisement))
  }
}
