import Foundation
import Testing

@testable import CampSensorsCore

@Test func shortFormIsTheLastTwoBytes() {
  let id = meterID("AA:BB:CC:DD:EE:FF")
  #expect(id.description == "AA:BB:CC:DD:EE:FF")
  #expect(id.shortForm == "EE:FF")
}

@Test func meterIDRoundTripsThroughJSONAndDictionaryKeys() throws {
  let id = meterID("aa:bb:cc:dd:ee:ff")
  let encoded = try JSONEncoder().encode(id)
  #expect(String(decoding: encoded, as: UTF8.self) == "\"AA:BB:CC:DD:EE:FF\"")
  let decoded = try JSONDecoder().decode(MeterID.self, from: encoded)
  #expect(decoded == id)

  let names = [id: "Tent"]
  let object =
    try JSONSerialization.jsonObject(with: JSONEncoder().encode(names)) as? [String: String]
  #expect(object?["AA:BB:CC:DD:EE:FF"] == "Tent")

  let roles: [PlaceRole: MeterID] = [.inside: id]
  let roleObject =
    try JSONSerialization.jsonObject(with: JSONEncoder().encode(roles)) as? [String: String]
  #expect(roleObject?["inside"] == "AA:BB:CC:DD:EE:FF")

  let legacy = Data(
    #"{"version":1,"selected":[],"names":{},"roles":{"tent":"AA:BB:CC:DD:EE:FF"}}"#.utf8)
  let loaded = try JSONDecoder().decode(MeterSettings.self, from: legacy)
  #expect(loaded.roles[.inside] == id)
  let saved =
    try JSONSerialization.jsonObject(with: JSONEncoder().encode(loaded.roles)) as? [String: String]
  #expect(saved?["inside"] == "AA:BB:CC:DD:EE:FF")
  #expect(saved?["tent"] == nil)
}

@Test func stalenessChangesAtThirtySeconds() {
  let heard = Date(timeIntervalSince1970: 1_700_000_000)
  let reading = Reading(
    temperature: Measurement(value: 10, unit: .celsius),
    humidityPercent: 40,
    batteryPercent: 90,
    rssi: -50,
    heardAt: heard,
    rawManufacturerData: Data(),
    rawServiceData: Data()
  )
  #expect(!reading.isStale(at: heard.addingTimeInterval(29)))
  #expect(reading.isStale(at: heard.addingTimeInterval(30)))
}

@Test func dewPointIsPinnedAndUndefinedAtZeroHumidity() {
  let temperature = Measurement(value: 20.0, unit: UnitTemperature.celsius)
  let dew = DewPoint.celsius(temperature: temperature, relativeHumidity: 50)
  #expect(dew != nil)
  #expect(abs((dew ?? 0) - 9.26) < 0.005)
  #expect(DewPoint.celsius(temperature: temperature, relativeHumidity: 0) == nil)
}

@Test func spreadConvertsTheDifferenceAndNotTheTemperatures() {
  let warmer = TemperatureSpread.fahrenheit(
    inside: Measurement(value: 15, unit: .celsius),
    outside: Measurement(value: 5, unit: .celsius)
  )
  let colder = TemperatureSpread.fahrenheit(
    inside: Measurement(value: 5, unit: .celsius),
    outside: Measurement(value: 10, unit: .celsius)
  )
  let same = TemperatureSpread.fahrenheit(
    inside: Measurement(value: 0, unit: .celsius),
    outside: Measurement(value: 0, unit: .celsius)
  )
  #expect(abs(warmer - 18) < 0.001)
  #expect(abs(colder - (-9)) < 0.001)
  #expect(abs(same) < 0.001)
}

@Test func labelPrefersNameThenRoleThenShortID() {
  let id = meterID("AA:BB:CC:DD:EE:FF")
  #expect(
    MeterLabel.make(name: "Hammock", role: .outside, id: id)
      == MeterLabel(text: "Hammock", isUnnamed: false))
  #expect(
    MeterLabel.make(name: nil, role: .outside, id: id)
      == MeterLabel(text: "Outside", isUnnamed: false))
  #expect(
    MeterLabel.make(name: nil, role: nil, id: id)
      == MeterLabel(text: "Meter EE:FF", isUnnamed: true))
}
