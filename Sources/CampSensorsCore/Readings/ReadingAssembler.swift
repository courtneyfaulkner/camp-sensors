import Foundation

/// Joins the separate packets one meter broadcasts into a single reading.
public struct ReadingAssembler: Sendable {
  public private(set) var snapshots: [MeterID: MeterSnapshot] = [:]

  private var meterIDByPeripheral: [UUID: MeterID] = [:]
  private var pendingBattery: [UUID: PendingBattery] = [:]
  private let decode: @Sendable (Advertisement) -> DecodedBroadcast

  public init(
    decode: @escaping @Sendable (Advertisement) -> DecodedBroadcast = BroadcastRouter.decode
  ) {
    self.decode = decode
  }

  /// The meter whose complete reading changed, or nil when the packet was ignored
  /// or did not yet complete a reading.
  public mutating func ingest(_ advertisement: Advertisement) -> MeterID? {
    let decoded = decode(advertisement)
    let hasTemperature = decoded.temperatureCelsius != nil && decoded.humidityPercent != nil
    let hasBattery = decoded.batteryPercent != nil
    if !hasTemperature && !hasBattery && decoded.meterID == nil {
      return nil
    }

    if let meterID = decoded.meterID {
      meterIDByPeripheral[advertisement.peripheralID] = meterID
    }

    guard let meterID = decoded.meterID ?? meterIDByPeripheral[advertisement.peripheralID] else {
      if let battery = decoded.batteryPercent {
        pendingBattery[advertisement.peripheralID] = PendingBattery(
          percent: battery,
          raw: decoded.serviceData
        )
      }
      return nil
    }

    var snapshot = snapshots[meterID] ?? MeterSnapshot(id: meterID)
    let readingBefore = snapshot.reading

    if let pending = pendingBattery.removeValue(forKey: advertisement.peripheralID) {
      snapshot.batteryPercent = pending.percent
      if let raw = pending.raw {
        snapshot.rawServiceData = raw
      }
    }

    if let battery = decoded.batteryPercent {
      snapshot.batteryPercent = battery
      if let raw = decoded.serviceData {
        snapshot.rawServiceData = raw
      }
    }

    if hasTemperature, let celsius = decoded.temperatureCelsius,
      let humidity = decoded.humidityPercent
    {
      snapshot.temperature = Measurement(value: celsius, unit: .celsius)
      snapshot.humidityPercent = humidity
      snapshot.heardAt = advertisement.timestamp
      if let raw = decoded.manufacturerData {
        snapshot.rawManufacturerData = raw
      }
    }

    snapshot.rssi = advertisement.rssi
    snapshots[meterID] = snapshot

    guard let readingAfter = snapshot.reading, readingAfter != readingBefore else {
      return nil
    }
    return meterID
  }

  public func reading(for id: MeterID) -> Reading? {
    snapshots[id]?.reading
  }
}

private struct PendingBattery: Equatable, Sendable {
  var percent: Int
  var raw: Data?
}
