import Foundation

public struct CaptureRecord: Equatable, Sendable {
  public var time: Date
  public var peripheral: String
  public var rssi: Int
  public var manufacturerData: String?
  public var serviceData: String?
  public var decoded: DecodedCapture?

  public struct DecodedCapture: Equatable, Sendable {
    public var id: String?
    public var temperatureC: Double?
    public var humidityPercent: Int?
    public var batteryPercent: Int?
  }

  public static func make(from advertisement: Advertisement) -> CaptureRecord? {
    guard BroadcastRouter.matches(advertisement) else { return nil }
    let decoded = BroadcastRouter.decode(advertisement)
    let fields: DecodedCapture?
    if decoded.isEmpty {
      fields = nil
    } else {
      fields = DecodedCapture(
        id: decoded.meterID?.description,
        temperatureC: decoded.temperatureCelsius.map(Formatting.oneDecimalNumber),
        humidityPercent: decoded.humidityPercent,
        batteryPercent: decoded.batteryPercent
      )
    }
    return CaptureRecord(
      time: advertisement.timestamp,
      peripheral: advertisement.peripheralID.uuidString,
      rssi: advertisement.rssi,
      manufacturerData: (advertisement.switchBotManufacturerData ?? advertisement.manufacturerData)?
        .hexString,
      serviceData: (advertisement.switchBotServiceData ?? advertisement.serviceData.values.first)?
        .hexString,
      decoded: fields
    )
  }
}

extension CaptureRecord: Encodable {
  enum CodingKeys: String, CodingKey {
    case time
    case peripheral
    case rssi
    case manufacturerData
    case serviceData
    case decoded
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(time, forKey: .time)
    try container.encode(peripheral, forKey: .peripheral)
    try container.encode(rssi, forKey: .rssi)
    try container.encodeNullable(manufacturerData, forKey: .manufacturerData)
    try container.encodeNullable(serviceData, forKey: .serviceData)
    try container.encodeNullable(decoded, forKey: .decoded)
  }
}

extension CaptureRecord.DecodedCapture: Encodable {
  enum CodingKeys: String, CodingKey {
    case id
    case temperatureC
    case humidityPercent
    case batteryPercent
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encodeNullable(id, forKey: .id)
    try container.encodeNullable(temperatureC.map(OneDecimal.init), forKey: .temperatureC)
    try container.encodeNullable(humidityPercent, forKey: .humidityPercent)
    try container.encodeNullable(batteryPercent, forKey: .batteryPercent)
  }
}
