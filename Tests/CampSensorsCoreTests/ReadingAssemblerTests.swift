import Foundation
import Testing

@testable import CampSensorsCore

struct Script: Sendable {
  var tent = meterID("AA:BB:CC:DD:00:01")
  var outside = meterID("AA:BB:CC:DD:00:02")
  var tentPeripheral = UUID()
  var outsidePeripheral = UUID()
  var stranger = UUID()

  func decode(_ advertisement: Advertisement) -> DecodedBroadcast {
    switch advertisement.manufacturerData {
    case Data([0x01]):
      return DecodedBroadcast(
        meterID: tent,
        temperatureCelsius: 15,
        humidityPercent: 40,
        manufacturerData: Data([0x01])
      )
    case Data([0x01, 0x02]):
      return DecodedBroadcast(
        meterID: tent,
        temperatureCelsius: 16,
        humidityPercent: 41,
        manufacturerData: Data([0x01, 0x02])
      )
    case Data([0x02]):
      return DecodedBroadcast(
        meterID: outside,
        temperatureCelsius: 5,
        humidityPercent: 80,
        manufacturerData: Data([0x02])
      )
    default:
      break
    }
    if advertisement.serviceData["FD3D"] == Data([80]) {
      return DecodedBroadcast(batteryPercent: 80, serviceData: Data([80]))
    }
    if advertisement.serviceData["FD3D"] == Data([100]) {
      return DecodedBroadcast(batteryPercent: 100, serviceData: Data([100]))
    }
    return .empty
  }
}

@Test func assemblerWaitsForTemperatureHumidityAndBattery() {
  let script = Script()
  var assembler = ReadingAssembler(decode: script.decode)
  let first = Date(timeIntervalSince1970: 1_000)
  let changed = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, manufacturer: Data([0x01]), at: first)
  )
  #expect(changed == nil)
  #expect(assembler.reading(for: script.tent) == nil)

  let published = assembler.ingest(
    advertisement(
      peripheral: script.tentPeripheral, service: Data([100]), at: first.addingTimeInterval(1))
  )
  #expect(published == script.tent)
  let reading = assembler.reading(for: script.tent)
  #expect(reading?.humidityPercent == 40)
  #expect(reading?.batteryPercent == 100)
  #expect(reading?.heardAt == first)
}

@Test func temperatureUpdateKeepsBatteryAndMovesHeardAt() {
  let script = Script()
  var assembler = ReadingAssembler(decode: script.decode)
  let first = Date(timeIntervalSince1970: 2_000)
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, manufacturer: Data([0x01]), at: first))
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, service: Data([100]), at: first))
  let later = first.addingTimeInterval(4)
  let changed = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, manufacturer: Data([0x01, 0x02]), at: later)
  )
  let reading = assembler.reading(for: script.tent)
  #expect(changed == script.tent)
  #expect(reading?.batteryPercent == 100)
  #expect(reading?.heardAt == later)
  #expect(reading?.temperature.converted(to: .celsius).value == 16)
}

@Test func batteryOnlyUpdateLeavesHeardAtAlone() {
  let script = Script()
  var assembler = ReadingAssembler(decode: script.decode)
  let first = Date(timeIntervalSince1970: 3_000)
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, manufacturer: Data([0x01]), at: first))
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, service: Data([100]), at: first))
  let later = first.addingTimeInterval(9)
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, service: Data([80]), rssi: -40, at: later))
  let reading = assembler.reading(for: script.tent)
  #expect(reading?.batteryPercent == 80)
  #expect(reading?.heardAt == first)
  #expect(reading?.rssi == -40)
}

@Test func serviceDataBeforeManufacturerDataStillCompletes() {
  let script = Script()
  var assembler = ReadingAssembler(decode: script.decode)
  let first = Date(timeIntervalSince1970: 4_000)
  let held = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, service: Data([100]), at: first)
  )
  #expect(held == nil)
  #expect(assembler.reading(for: script.tent) == nil)
  let named = first.addingTimeInterval(2)
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, manufacturer: Data([0x01]), at: named)
  )
  let reading = assembler.reading(for: script.tent)
  #expect(reading?.batteryPercent == 100)
  #expect(reading?.heardAt == named)
}

@Test func twoMetersStayDistinct() {
  let script = Script()
  var assembler = ReadingAssembler(decode: script.decode)
  let now = Date(timeIntervalSince1970: 5_000)
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, manufacturer: Data([0x01]), at: now))
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, service: Data([100]), at: now))
  _ = assembler.ingest(
    advertisement(peripheral: script.outsidePeripheral, manufacturer: Data([0x02]), at: now))
  _ = assembler.ingest(
    advertisement(peripheral: script.outsidePeripheral, service: Data([80]), at: now))
  #expect(assembler.reading(for: script.tent)?.humidityPercent == 40)
  #expect(assembler.reading(for: script.outside)?.humidityPercent == 80)
  #expect(assembler.reading(for: script.tent)?.batteryPercent == 100)
  #expect(assembler.reading(for: script.outside)?.batteryPercent == 80)
}

@Test func malformedPacketLeavesTheReadingUnchanged() {
  let script = Script()
  var assembler = ReadingAssembler(decode: script.decode)
  let now = Date(timeIntervalSince1970: 6_000)
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, manufacturer: Data([0x01]), at: now))
  _ = assembler.ingest(
    advertisement(peripheral: script.tentPeripheral, service: Data([100]), at: now))
  let before = assembler.reading(for: script.tent)
  let changed = assembler.ingest(
    advertisement(
      peripheral: script.tentPeripheral, manufacturer: Data([0xFF]), at: now.addingTimeInterval(3))
  )
  #expect(changed == nil)
  #expect(assembler.reading(for: script.tent) == before)
}

@Test func unrelatedDeviceCreatesNothing() {
  let script = Script()
  var assembler = ReadingAssembler(decode: script.decode)
  let changed = assembler.ingest(
    advertisement(peripheral: script.stranger, manufacturer: Data([0x00, 0x11]), at: Date())
  )
  #expect(changed == nil)
  #expect(assembler.snapshots.isEmpty)
}

@Test func captureRecordKeepsSwitchBotPacketsAndDropsOthers() {
  let now = Date(timeIntervalSince1970: 7_000)
  let meter = Advertisement(
    peripheralID: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
    manufacturerData: Data([0x69, 0x09, 0xAA]),
    serviceData: ["FD3D": Data([0x77])],
    rssi: -55,
    timestamp: now
  )
  let other = Advertisement(
    peripheralID: UUID(),
    manufacturerData: Data([0x4C, 0x00]),
    serviceData: [:],
    rssi: -70,
    timestamp: now
  )
  let record = CaptureRecord.make(from: meter)
  #expect(record?.manufacturerData == "6909aa")
  #expect(record?.serviceData == "77")
  #expect(record?.decoded == nil)
  #expect(CaptureRecord.make(from: other) == nil)
}
