import Foundation
import Testing

@testable import CampSensorsCore

@MainActor
@Test func selectionOrderSurvivesReloadAndNewMetersStayUnselected() {
  let store = MemorySelectionStore()
  let now = Date(timeIntervalSince1970: 10_000)
  let first = MeterRegistry(store: store, now: now, decode: SelectionScript().decode)
  let script = SelectionScript()
  first.select(script.a)
  first.select(script.b)
  _ = first.ingest(script.heard(script.c, celsius: 8, rssi: -70, at: now))
  #expect(first.settings.selected == [script.a, script.b])
  #expect(!first.settings.selected.contains(script.c))

  let reloaded = MeterRegistry(store: store, now: now)
  #expect(reloaded.settings.selected == [script.a, script.b])
  #expect(reloaded.userMeters.map(\.snapshot) == [nil, nil])
  #expect(reloaded.otherMeters.isEmpty)
}

@MainActor
@Test func deselectingAnAbsentMeterDropsItUntilItIsHeard() {
  let store = MemorySelectionStore()
  let registry = MeterRegistry(store: store, now: Date())
  let id = meterID("AA:BB:CC:DD:10:01")
  registry.select(id)
  registry.deselect(id)
  #expect(registry.userMeters.isEmpty)
  #expect(registry.otherMeters.isEmpty)
  #expect(registry.settings.selected.isEmpty)
}

@MainActor
@Test func namesAreTrimmedKeptAndCleared() {
  let store = MemorySelectionStore()
  let registry = MeterRegistry(store: store, now: Date())
  let id = meterID("AA:BB:CC:DD:10:02")
  registry.select(id)
  registry.rename(id, to: "  Back porch ")
  #expect(registry.settings.names[id] == "Back porch")
  registry.deselect(id)
  registry.select(id)
  #expect(registry.settings.names[id] == "Back porch")

  let reloaded = MeterRegistry(store: store, now: Date())
  #expect(reloaded.settings.names[id] == "Back porch")

  reloaded.rename(id, to: " \n ")
  #expect(reloaded.settings.names[id] == nil)
}

@MainActor
@Test func assigningARoleMovesItOffThePreviousMeter() {
  let store = MemorySelectionStore()
  let registry = MeterRegistry(store: store, now: Date())
  let a = meterID("AA:BB:CC:DD:10:03")
  let b = meterID("AA:BB:CC:DD:10:04")
  registry.assign(role: .inside, to: a)
  registry.assign(role: .inside, to: b)
  #expect(registry.settings.role(for: b) == .inside)
  #expect(registry.settings.role(for: a) == nil)

  let reloaded = MeterRegistry(store: store, now: Date())
  #expect(reloaded.settings.role(for: b) == .inside)
}

@MainActor
@Test func otherListShowsOnlyUnselectedMetersStrongestFirst() {
  let script = SelectionScript()
  let now = Date(timeIntervalSince1970: 20_000)
  let registry = MeterRegistry(store: MemorySelectionStore(), now: now, decode: script.decode)
  _ = registry.ingest(script.heard(script.a, celsius: 15, rssi: -80, at: now))
  _ = registry.ingest(script.heard(script.b, celsius: 10, rssi: -40, at: now))
  _ = registry.ingest(script.heard(script.c, celsius: 8, rssi: -70, at: now))
  registry.select(script.a)
  registry.select(script.b)
  #expect(registry.userMeters.map(\.id) == [script.a, script.b])
  #expect(registry.otherMeters.map(\.id) == [script.c])
  #expect(registry.otherMeters.first?.reading?.temperature.converted(to: .celsius).value == 8)

  registry.deselect(script.a)
  #expect(registry.otherMeters.map(\.id) == [script.c, script.a])
}

@MainActor
@Test func otherListDropsAMeterAfterFiveMinutes() {
  let script = SelectionScript()
  let heard = Date(timeIntervalSince1970: 30_000)
  let registry = MeterRegistry(store: MemorySelectionStore(), now: heard, decode: script.decode)
  _ = registry.ingest(script.heard(script.c, celsius: 8, rssi: -70, at: heard))
  registry.tick(heard.addingTimeInterval(5 * 60 - 1))
  #expect(registry.otherMeters.map(\.id) == [script.c])
  registry.tick(heard.addingTimeInterval(5 * 60))
  #expect(registry.otherMeters.isEmpty)
}

@Test func settingsRoundTripThroughMemoryAndFileStores() throws {
  let id = meterID("AA:BB:CC:DD:10:05")
  var settings = MeterSettings()
  settings.selected = [id]
  settings.names[id] = "Tent"
  settings.roles[.inside] = id

  let memory = MemorySelectionStore()
  memory.save(settings)
  #expect(memory.load() == settings)

  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  let url = directory.appendingPathComponent("settings.json")
  let file = FileSelectionStore(fileURL: url, movesCorruptAside: true)
  file.save(settings)
  #expect(FileSelectionStore(fileURL: url, movesCorruptAside: false).load() == settings)
}

@Test func corruptSettingsLoadEmptyWithoutBeingOverwritten() throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  let url = directory.appendingPathComponent("settings.json")
  let original = Data("not json".utf8)
  try original.write(to: url)

  let app = FileSelectionStore(fileURL: url, movesCorruptAside: true)
  #expect(app.load() == MeterSettings())
  let backup = directory.appendingPathComponent("settings.corrupt.json")
  #expect(try Data(contentsOf: backup) == original)
  #expect(!FileManager.default.fileExists(atPath: url.path))

  let cliDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(
    UUID().uuidString)
  try FileManager.default.createDirectory(at: cliDirectory, withIntermediateDirectories: true)
  let cliURL = cliDirectory.appendingPathComponent("settings.json")
  try original.write(to: cliURL)
  let cli = FileSelectionStore(fileURL: cliURL, movesCorruptAside: false)
  #expect(cli.load() == MeterSettings())
  #expect(try Data(contentsOf: cliURL) == original)
}

private struct SelectionScript: Sendable {
  var a = meterID("AA:BB:CC:DD:20:01")
  var b = meterID("AA:BB:CC:DD:20:02")
  var c = meterID("AA:BB:CC:DD:20:03")
  var peripherals = [MeterID: UUID]()

  init() {
    peripherals[a] = UUID()
    peripherals[b] = UUID()
    peripherals[c] = UUID()
  }

  func heard(_ id: MeterID, celsius: Double, rssi: Int, at date: Date) -> Advertisement {
    Advertisement(
      peripheralID: peripherals[id]!,
      manufacturerData: id.raw,
      serviceData: ["FD3D": Data([UInt8(celsius)])],
      rssi: rssi,
      timestamp: date
    )
  }

  func decode(_ advertisement: Advertisement) -> DecodedBroadcast {
    guard let raw = advertisement.manufacturerData, let id = MeterID(raw: raw),
      let byte = advertisement.serviceData["FD3D"]?.first
    else {
      return .empty
    }
    return DecodedBroadcast(
      meterID: id,
      temperatureCelsius: Double(byte),
      humidityPercent: 50,
      batteryPercent: 90,
      manufacturerData: raw,
      serviceData: Data([90])
    )
  }
}
