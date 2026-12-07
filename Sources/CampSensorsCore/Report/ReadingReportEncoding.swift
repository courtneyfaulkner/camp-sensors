import Foundation

extension SuccinctReadingReport: Encodable {
  enum CodingKeys: String, CodingKey {
    case schemaVersion
    case bluetooth
    case meters
    case spreadF
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(schemaVersion, forKey: .schemaVersion)
    try container.encode(bluetooth, forKey: .bluetooth)
    try container.encode(meters, forKey: .meters)
    try container.encodeNullable(spreadF.map(OneDecimal.init), forKey: .spreadF)
  }
}

extension SuccinctReadingReport.SuccinctMeter: Encodable {
  enum CodingKeys: String, CodingKey {
    case label
    case role
    case temperatureF
    case humidityPercent
    case dewPointF
    case ageSeconds
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(label, forKey: .label)
    try container.encodeNullable(role, forKey: .role)
    try container.encodeNullable(temperatureF.map(OneDecimal.init), forKey: .temperatureF)
    try container.encodeNullable(humidityPercent, forKey: .humidityPercent)
    try container.encodeNullable(dewPointF.map(OneDecimal.init), forKey: .dewPointF)
    try container.encodeNullable(ageSeconds, forKey: .ageSeconds)
  }
}

extension VerboseReadingReport: Encodable {
  enum CodingKeys: String, CodingKey {
    case schemaVersion
    case bluetooth
    case scannedAt
    case scanSeconds
    case settingsPath
    case meters
    case others
    case spreadF
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(schemaVersion, forKey: .schemaVersion)
    try container.encode(bluetooth, forKey: .bluetooth)
    try container.encode(scannedAt, forKey: .scannedAt)
    try container.encode(OneDecimal(value: scanSeconds), forKey: .scanSeconds)
    try container.encode(settingsPath, forKey: .settingsPath)
    try container.encode(meters, forKey: .meters)
    try container.encode(others, forKey: .others)
    try container.encodeNullable(spreadF.map(OneDecimal.init), forKey: .spreadF)
  }
}

extension VerboseReadingReport.VerboseMeter: Encodable {
  enum CodingKeys: String, CodingKey {
    case label
    case role
    case temperatureF
    case humidityPercent
    case dewPointF
    case ageSeconds
    case id
    case shortId
    case name
    case selected
    case temperatureC
    case batteryPercent
    case dewPointC
    case rssi
    case heardAt
    case raw
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(label, forKey: .label)
    try container.encodeNullable(role, forKey: .role)
    try container.encodeNullable(temperatureF.map(OneDecimal.init), forKey: .temperatureF)
    try container.encodeNullable(humidityPercent, forKey: .humidityPercent)
    try container.encodeNullable(dewPointF.map(OneDecimal.init), forKey: .dewPointF)
    try container.encodeNullable(ageSeconds, forKey: .ageSeconds)
    try container.encode(id, forKey: .id)
    try container.encode(shortId, forKey: .shortId)
    try container.encodeNullable(name, forKey: .name)
    try container.encode(selected, forKey: .selected)
    try container.encodeNullable(temperatureC.map(OneDecimal.init), forKey: .temperatureC)
    try container.encodeNullable(batteryPercent, forKey: .batteryPercent)
    try container.encodeNullable(dewPointC.map(OneDecimal.init), forKey: .dewPointC)
    try container.encodeNullable(rssi, forKey: .rssi)
    try container.encodeNullable(heardAt, forKey: .heardAt)
    try container.encode(
      RawPayloads(manufacturerData: rawManufacturerData, serviceData: rawServiceData), forKey: .raw)
  }
}

private struct RawPayloads: Encodable {
  var manufacturerData: String?
  var serviceData: String?

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encodeNullable(manufacturerData, forKey: .manufacturerData)
    try container.encodeNullable(serviceData, forKey: .serviceData)
  }

  enum CodingKeys: String, CodingKey {
    case manufacturerData
    case serviceData
  }
}
