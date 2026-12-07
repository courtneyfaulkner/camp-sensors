import Foundation

@testable import CampSensorsCore

func meterID(_ hex: String) -> MeterID {
  guard let id = MeterID(hex: hex) else {
    fatalError("Bad test MAC \(hex)")
  }
  return id
}

func snapshot(
  _ id: MeterID,
  celsius: Double,
  humidity: Int = 50,
  battery: Int = 100,
  rssi: Int = -60,
  at date: Date,
  rawManufacturer: Data = Data([0x69, 0x09]),
  rawService: Data = Data([0x64])
) -> MeterSnapshot {
  MeterSnapshot(
    id: id,
    temperature: Measurement(value: celsius, unit: .celsius),
    humidityPercent: humidity,
    batteryPercent: battery,
    rssi: rssi,
    heardAt: date,
    rawManufacturerData: rawManufacturer,
    rawServiceData: rawService
  )
}

func advertisement(
  peripheral: UUID,
  manufacturer: Data? = nil,
  service: Data? = nil,
  rssi: Int = -60,
  at date: Date
) -> Advertisement {
  var serviceData: [String: Data] = [:]
  if let service {
    serviceData["FD3D"] = service
  }
  return Advertisement(
    peripheralID: peripheral,
    manufacturerData: manufacturer,
    serviceData: serviceData,
    rssi: rssi,
    timestamp: date
  )
}

func jsonObject(_ value: some Encodable) throws -> Any {
  let data = try ReportJSON.encoder(pretty: false).encode(value)
  return try JSONSerialization.jsonObject(with: data)
}

func jsonText(_ value: some Encodable) throws -> String {
  let data = try ReportJSON.encoder(pretty: false).encode(value)
  return String(decoding: data, as: UTF8.self)
}
