import Foundation

public struct Reading: Equatable, Sendable {
  public var temperature: Measurement<UnitTemperature>
  public var humidityPercent: Int
  public var batteryPercent: Int
  public var rssi: Int
  public var heardAt: Date
  public var rawManufacturerData: Data
  public var rawServiceData: Data

  public static let staleAfter: TimeInterval = 30

  public init(
    temperature: Measurement<UnitTemperature>,
    humidityPercent: Int,
    batteryPercent: Int,
    rssi: Int,
    heardAt: Date,
    rawManufacturerData: Data,
    rawServiceData: Data
  ) {
    self.temperature = temperature
    self.humidityPercent = humidityPercent
    self.batteryPercent = batteryPercent
    self.rssi = rssi
    self.heardAt = heardAt
    self.rawManufacturerData = rawManufacturerData
    self.rawServiceData = rawServiceData
  }

  public func isStale(at now: Date) -> Bool {
    now.timeIntervalSince(heardAt) >= Self.staleAfter
  }
}

/// What is known about a meter so far. Fields stay nil until that part of a broadcast arrives.
public struct MeterSnapshot: Equatable, Sendable, Identifiable {
  public var id: MeterID
  public var temperature: Measurement<UnitTemperature>?
  public var humidityPercent: Int?
  public var batteryPercent: Int?
  public var rssi: Int?
  public var heardAt: Date?
  public var rawManufacturerData: Data?
  public var rawServiceData: Data?

  public init(
    id: MeterID,
    temperature: Measurement<UnitTemperature>? = nil,
    humidityPercent: Int? = nil,
    batteryPercent: Int? = nil,
    rssi: Int? = nil,
    heardAt: Date? = nil,
    rawManufacturerData: Data? = nil,
    rawServiceData: Data? = nil
  ) {
    self.id = id
    self.temperature = temperature
    self.humidityPercent = humidityPercent
    self.batteryPercent = batteryPercent
    self.rssi = rssi
    self.heardAt = heardAt
    self.rawManufacturerData = rawManufacturerData
    self.rawServiceData = rawServiceData
  }

  public var reading: Reading? {
    guard let temperature, let humidityPercent, let batteryPercent, let rssi, let heardAt else {
      return nil
    }
    return Reading(
      temperature: temperature,
      humidityPercent: humidityPercent,
      batteryPercent: batteryPercent,
      rssi: rssi,
      heardAt: heardAt,
      rawManufacturerData: rawManufacturerData ?? Data(),
      rawServiceData: rawServiceData ?? Data()
    )
  }
}
