import Foundation

public struct Advertisement: Equatable, Sendable {
  public var peripheralID: UUID
  public var manufacturerData: Data?
  public var serviceData: [String: Data]
  public var rssi: Int
  public var timestamp: Date

  public init(
    peripheralID: UUID,
    manufacturerData: Data?,
    serviceData: [String: Data],
    rssi: Int,
    timestamp: Date
  ) {
    self.peripheralID = peripheralID
    self.manufacturerData = manufacturerData
    self.serviceData = serviceData
    self.rssi = rssi
    self.timestamp = timestamp
  }

  public static let switchBotCompanyID: UInt16 = 0x0969
  public static let switchBotServiceUUID = "FD3D"

  public var manufacturerCompanyID: UInt16? {
    guard let manufacturerData, manufacturerData.count >= 2 else { return nil }
    return UInt16(manufacturerData[0]) | (UInt16(manufacturerData[1]) << 8)
  }

  public var switchBotManufacturerData: Data? {
    guard manufacturerCompanyID == Self.switchBotCompanyID else { return nil }
    return manufacturerData
  }

  public var switchBotServiceData: Data? {
    for (uuid, data) in serviceData {
      let normalized = uuid.uppercased()
      if normalized == Self.switchBotServiceUUID
        || normalized == "0000FD3D-0000-1000-8000-00805F9B34FB"
      {
        return data
      }
    }
    return nil
  }

  public var isSwitchBot: Bool {
    switchBotManufacturerData != nil || switchBotServiceData != nil
  }
}

public enum BluetoothAvailability: String, Codable, Sendable, Equatable {
  case starting
  case ready
  case unauthorized
  case poweredOff
  case unsupported
}

public enum ScannerEvent: Sendable, Equatable {
  case availability(BluetoothAvailability)
  case advertisement(Advertisement)
}
