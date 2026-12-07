import Foundation
import Testing

@testable import CampSensorsCore

struct Fixture: Decodable {
  var manufacturerData: String
  var serviceDataFD3D: String
  var display: Display

  struct Display: Decodable {
    var temperatureC: Double
    var humidityPercent: Int
    var batteryPercent: Int
  }
}

@Test(arguments: ["meter-5858", "meter-1f11", "below-freezing"])
func decoderReproducesFixture(_ name: String) throws {
  let fixture = try loadFixture(name)
  let decoded = OutdoorMeterDecoder.decode(
    advertisement(
      manufacturer: data(hex: fixture.manufacturerData),
      service: data(hex: fixture.serviceDataFD3D)
    )
  )
  #expect(decoded.temperatureCelsius == fixture.display.temperatureC)
  #expect(decoded.humidityPercent == fixture.display.humidityPercent)
  #expect(decoded.batteryPercent == fixture.display.batteryPercent)
  let mac = String(fixture.manufacturerData.dropFirst(4).prefix(12))
  #expect(decoded.meterID?.description.replacingOccurrences(of: ":", with: "") == mac.uppercased())
}

@Test func decoderRejectsPacketsThatAreNotAReading() {
  #expect(OutdoorMeterDecoder.decode(advertisement(manufacturer: data(hex: "4c000102"))).isEmpty)

  #expect(
    OutdoorMeterDecoder.decode(
      advertisement(manufacturer: data(hex: "6909aabbccddee"), service: data(hex: "7700e4"))
    ).temperatureCelsius == nil
  )

  #expect(
    OutdoorMeterDecoder.decode(advertisement(service: data(hex: "540064"))).isEmpty
  )

  let tooHumid = OutdoorMeterDecoder.decode(
    advertisement(manufacturer: data(hex: "6909aabbccddeeff0000050365"))
  )
  #expect(tooHumid.temperatureCelsius == nil)
  #expect(tooHumid.humidityPercent == nil)

  #expect(
    OutdoorMeterDecoder.decode(advertisement(service: data(hex: "770065"))).batteryPercent == nil
  )
}

@Test func routerUsesTheFirstHandlerThatReturnsAReading() {
  let apple = advertisement(manufacturer: data(hex: "4c000102"))
  let skips = BroadcastHandler(
    name: "Skips",
    matches: { _ in false },
    decode: { _ in DecodedBroadcast(temperatureCelsius: 9) }
  )
  let empty = BroadcastHandler(
    name: "Matches without a reading",
    matches: { $0.manufacturerCompanyID == 0x004C },
    decode: { _ in .empty }
  )
  let example = BroadcastHandler(
    name: "Example",
    matches: { $0.manufacturerCompanyID == 0x004C },
    decode: { _ in DecodedBroadcast(temperatureCelsius: 1, humidityPercent: 1, batteryPercent: 1) }
  )
  #expect(BroadcastRouter.decode(apple, using: [skips, empty, example]).temperatureCelsius == 1)
  #expect(BroadcastRouter.matches(apple, using: [example]))
  #expect(BroadcastRouter.decode(apple).isEmpty)
}

private func loadFixture(_ name: String) throws -> Fixture {
  let url = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("Fixtures/\(name).json")
  return try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url))
}

private func data(hex: String) -> Data {
  var bytes = Data()
  var index = hex.startIndex
  while index < hex.endIndex {
    let next = hex.index(index, offsetBy: 2)
    bytes.append(UInt8(hex[index..<next], radix: 16)!)
    index = next
  }
  return bytes
}

private func advertisement(manufacturer: Data? = nil, service: Data? = nil) -> Advertisement {
  var serviceData: [String: Data] = [:]
  if let service {
    serviceData["FD3D"] = service
  }
  return Advertisement(
    peripheralID: UUID(),
    manufacturerData: manufacturer,
    serviceData: serviceData,
    rssi: -60,
    timestamp: Date()
  )
}
