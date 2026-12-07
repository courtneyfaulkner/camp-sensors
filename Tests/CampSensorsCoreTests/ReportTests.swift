import Foundation
import Testing

@testable import CampSensorsCore

private let now = Date(timeIntervalSince1970: 1_700_000_000)
private let tent = meterID("AA:BB:CC:DD:EE:FF")
private let outside = meterID("11:22:33:44:55:66")

@Test func succinctJSONCarriesVersionLabelsAndNulls() throws {
  var settings = MeterSettings(selected: [tent, outside])
  settings.roles[.inside] = tent
  let report = ReadingReport.succinct(
    settings: settings,
    snapshots: [
      tent: snapshot(tent, celsius: 15, humidity: 80, at: now.addingTimeInterval(-2))
    ],
    availability: .ready,
    now: now
  )
  #expect(report.schemaVersion == 1)
  #expect(report.meters.map(\.label) == ["Inside", "Meter 55:66"])
  #expect(report.meters[0].role == "inside")
  #expect(report.meters[0].temperatureF == 59)
  #expect(report.meters[0].humidityPercent == 80)
  #expect(report.meters[0].dewPointF != nil)
  #expect(report.meters[0].ageSeconds == 2)
  #expect(report.meters[1].temperatureF == nil)
  #expect(report.spreadF == nil)

  let object = try jsonObject(report) as? [String: Any]
  #expect(object?["spreadF"] is NSNull)
  #expect((object?["meters"] as? [Any])?.count == 2)
  let text = try jsonText(report)
  #expect(text.contains("\"ageSeconds\":2"))
  #expect(text.firstIndex(of: "b")! < text.firstIndex(of: "m")!)
  let bluetooth = text.range(of: "\"bluetooth\"")!
  let meters = text.range(of: "\"meters\"")!
  let version = text.range(of: "\"schemaVersion\"")!
  let spread = text.range(of: "\"spreadF\"")!
  #expect(bluetooth.lowerBound < meters.lowerBound)
  #expect(meters.lowerBound < version.lowerBound)
  #expect(version.lowerBound < spread.lowerBound)
}

@Test func verboseJSONAddsIdentityRawPayloadsAndOthers() throws {
  var settings = MeterSettings(selected: [tent])
  settings.roles[.inside] = tent
  let report = ReadingReport.verbose(
    settings: settings,
    snapshots: [
      tent: snapshot(
        tent, celsius: 15, humidity: 80, battery: 100, rssi: -61, at: now.addingTimeInterval(-2)),
      outside: snapshot(outside, celsius: 5, at: now.addingTimeInterval(-3)),
    ],
    availability: .ready,
    now: now,
    scannedAt: now,
    scanSeconds: 1.24,
    settingsPath: "/tmp/settings.json"
  )
  #expect(report.meters.count == 1)
  #expect(report.meters[0].selected == true)
  #expect(report.meters[0].id == "AA:BB:CC:DD:EE:FF")
  #expect(report.meters[0].shortId == "EE:FF")
  #expect(report.meters[0].temperatureC == 15)
  #expect(report.meters[0].batteryPercent == 100)
  #expect(report.meters[0].rssi == -61)
  #expect(report.meters[0].rawManufacturerData == "6909")
  #expect(report.others.map(\.id) == ["11:22:33:44:55:66"])
  #expect(report.others[0].selected == false)
  #expect(report.scanSeconds == 1.2)
  let text = try jsonText(report)
  #expect(text.contains("\"manufacturerData\":\"6909\""))
  #expect(text.contains("\"heardAt\":\"2023-11-14T22:13:18Z\""))
  for key in ["label", "role", "temperatureF", "humidityPercent", "dewPointF", "ageSeconds"] {
    #expect(text.contains("\"\(key)\""))
  }
}

@Test func readSessionStopsWhenReadingsAreComplete() {
  let selected = [tent]
  let waiting = ReadRequest(
    selectedIDs: selected,
    completeIDs: [],
    availability: .ready,
    elapsed: 1,
    timeout: 15,
    verbose: false
  )
  #expect(ReadSession.decide(waiting) == .keepListening)
  var done = waiting
  done.completeIDs = [tent]
  done.elapsed = 2
  #expect(ReadSession.decide(done) == .finish(.success))
}

@Test func readSessionStopsImmediatelyWhenNothingIsSelectedUnlessVerbose() {
  let empty = ReadRequest(
    selectedIDs: [],
    completeIDs: [],
    availability: .ready,
    elapsed: 0,
    timeout: 15,
    verbose: false
  )
  #expect(ReadSession.decide(empty) == .finish(.success))
  var verbose = empty
  verbose.verbose = true
  #expect(ReadSession.decide(verbose) == .keepListening)
  verbose.elapsed = 15
  #expect(ReadSession.decide(verbose) == .finish(.success))
}

@Test func readSessionExitCodesFollowBluetoothAndTimeouts() {
  let base = ReadRequest(
    selectedIDs: [tent],
    completeIDs: [],
    availability: .ready,
    elapsed: 15,
    timeout: 15,
    verbose: false
  )
  #expect(ReadSession.decide(base) == .finish(.incomplete))

  for availability in [BluetoothAvailability.unauthorized, .poweredOff, .unsupported] {
    var request = base
    request.availability = availability
    request.elapsed = 0
    #expect(ReadSession.decide(request) == .finish(.unavailable))
  }

  var starting = base
  starting.availability = .starting
  starting.elapsed = 14
  #expect(ReadSession.decide(starting) == .keepListening)
  starting.elapsed = 15
  #expect(ReadSession.decide(starting) == .finish(.unavailable))
}
