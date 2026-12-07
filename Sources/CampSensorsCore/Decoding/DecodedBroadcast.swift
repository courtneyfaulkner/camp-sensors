import Foundation

/// The parts of one advertisement that decoded. Nil fields were not in that packet.
public struct DecodedBroadcast: Equatable, Sendable {
  public var meterID: MeterID?
  public var temperatureCelsius: Double?
  public var humidityPercent: Int?
  public var batteryPercent: Int?
  public var manufacturerData: Data?
  public var serviceData: Data?

  public init(
    meterID: MeterID? = nil,
    temperatureCelsius: Double? = nil,
    humidityPercent: Int? = nil,
    batteryPercent: Int? = nil,
    manufacturerData: Data? = nil,
    serviceData: Data? = nil
  ) {
    self.meterID = meterID
    self.temperatureCelsius = temperatureCelsius
    self.humidityPercent = humidityPercent
    self.batteryPercent = batteryPercent
    self.manufacturerData = manufacturerData
    self.serviceData = serviceData
  }

  public static let empty = DecodedBroadcast()

  public var isEmpty: Bool {
    meterID == nil && temperatureCelsius == nil && humidityPercent == nil && batteryPercent == nil
  }
}
