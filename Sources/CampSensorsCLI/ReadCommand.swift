import ArgumentParser
import CampSensorsBluetooth
import CampSensorsCore
import Foundation

struct ReadCommand: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "read",
    abstract: "Print selected meter readings as JSON."
  )

  @Flag(name: .long, help: "Include identity, battery, raw payloads, and nearby meters.")
  var verbose = false

  @Option(name: .long, help: "Seconds to wait for the selected meters.")
  var timeout: Double = 15

  @Flag(name: .long, help: "Print JSON on a single line.")
  var compact = false

  func validate() throws {
    guard timeout > 0, timeout.isFinite else {
      throw ValidationError("timeout must be a positive number of seconds")
    }
  }

  func run() async throws {
    let settingsURL = SettingsLocation.url()
    let store = FileSelectionStore(fileURL: settingsURL, movesCorruptAside: false)
    let settings = store.load()
    let scanner = BluetoothScanner()
    let inbox = EventInbox()
    let consumer = Task {
      for await event in scanner.events {
        if Task.isCancelled { break }
        inbox.add(event)
      }
    }
    defer {
      consumer.cancel()
      scanner.stop()
    }
    scanner.start()

    var assembler = ReadingAssembler()
    var availability = BluetoothAvailability.starting
    let started = Date()

    while true {
      for event in inbox.drain() {
        switch event {
        case .availability(let value):
          availability = value
        case .advertisement(let advertisement):
          _ = assembler.ingest(advertisement)
        }
      }
      let elapsed = Date().timeIntervalSince(started)
      let complete = Set(
        assembler.snapshots.compactMap { id, snapshot in
          snapshot.reading == nil ? nil : id
        })
      let decision = ReadSession.decide(
        ReadRequest(
          selectedIDs: settings.selected,
          completeIDs: complete,
          availability: availability,
          elapsed: elapsed,
          timeout: timeout,
          verbose: verbose
        )
      )
      if case .finish(let exit) = decision {
        try emit(
          settings: settings,
          snapshots: assembler.snapshots,
          availability: availability,
          started: started,
          settingsURL: settingsURL,
          exit: exit
        )
        return
      }
      try await Task.sleep(for: .milliseconds(100))
    }
  }

  private func emit(
    settings: MeterSettings,
    snapshots: [MeterID: MeterSnapshot],
    availability: BluetoothAvailability,
    started: Date,
    settingsURL: URL,
    exit: ReadExit
  ) throws {
    let now = Date()
    let reportedAvailability = reported(availability)
    let pretty = !compact && isatty(STDOUT_FILENO) != 0
    let encoder = ReportJSON.encoder(pretty: pretty)
    let data: Data
    if verbose {
      let report = ReadingReport.verbose(
        settings: settings,
        snapshots: snapshots,
        availability: reportedAvailability,
        now: now,
        scannedAt: now,
        scanSeconds: now.timeIntervalSince(started),
        settingsPath: settingsURL.path
      )
      data = try encoder.encode(report)
    } else {
      let report = ReadingReport.succinct(
        settings: settings,
        snapshots: snapshots,
        availability: reportedAvailability,
        now: now
      )
      data = try encoder.encode(report)
    }
    var output = data
    output.append(0x0A)
    FileHandle.standardOutput.write(output)
    if let message = explanation(
      exit: exit,
      settings: settings,
      snapshots: snapshots,
      availability: reportedAvailability
    ) {
      FileHandle.standardError.write(Data((message + "\n").utf8))
    }
    throw ExitCode(rawValue: Int32(exit.rawValue))
  }

  private func reported(_ availability: BluetoothAvailability) -> BluetoothAvailability {
    availability == .starting ? .unsupported : availability
  }

  private func explanation(
    exit: ReadExit,
    settings: MeterSettings,
    snapshots: [MeterID: MeterSnapshot],
    availability: BluetoothAvailability
  ) -> String? {
    switch exit {
    case .success:
      guard settings.selected.isEmpty, !verbose else { return nil }
      return "Select meters in Camp Sensors, or run camp-sensors --verbose to see nearby meters."
    case .incomplete:
      let missing = settings.selected.filter { snapshots[$0]?.reading == nil }
      let labels = missing.map { id in
        MeterLabel.make(name: settings.names[id], role: settings.role(for: id), id: id).text
      }
      return "Not heard: \(labels.joined(separator: ", "))."
    case .unavailable:
      switch availability {
      case .poweredOff:
        return "Bluetooth is off."
      case .unauthorized:
        return
          "Bluetooth permission is missing. Allow Bluetooth for \(launchingAppName()) in System Settings › Privacy & Security › Bluetooth."
      case .unsupported, .starting, .ready:
        return "Bluetooth Low Energy is not available on this Mac."
      }
    }
  }
}

enum SettingsLocation {
  static func url() -> URL {
    if let path = ProcessInfo.processInfo.environment["CAMP_SENSORS_SETTINGS"], !path.isEmpty {
      return URL(fileURLWithPath: path)
    }
    return FileSelectionStore.defaultURL
  }
}
