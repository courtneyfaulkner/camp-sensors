import ArgumentParser
import CampSensorsBluetooth
import CampSensorsCore
import Foundation

struct CaptureCommand: AsyncParsableCommand {
  static let configuration = CommandConfiguration(
    commandName: "capture",
    abstract: "Print one JSON object per advertisement a meter handler owns."
  )

  @Option(name: .long, help: "Stop after this many seconds. Waits for Control-C when omitted.")
  var duration: Double?

  func validate() throws {
    if let duration, duration <= 0 || !duration.isFinite {
      throw ValidationError("duration must be a positive number of seconds")
    }
  }

  func run() async throws {
    let scanner = BluetoothScanner()
    let encoder = ReportJSON.encoder(pretty: false)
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

    let interrupt = InterruptFlag()
    let signal = InterruptFlag.install(interrupt)
    defer { signal.cancel() }

    let started = ContinuousClock.now
    while !interrupt.isTripped {
      if let duration, started.duration(to: .now) >= .seconds(duration) {
        break
      }
      for event in inbox.drain() {
        guard case .advertisement(let advertisement) = event,
          let record = CaptureRecord.make(from: advertisement)
        else { continue }
        var line = try encoder.encode(record)
        line.append(0x0A)
        FileHandle.standardOutput.write(line)
      }
      try await Task.sleep(for: .milliseconds(100))
    }
  }
}
