import AppKit
import CampSensorsBluetooth
import CampSensorsCore
import Observation
import os

@MainActor
@Observable
final class AppModel {
  let registry: MeterRegistry
  private let scanner = BluetoothScanner()
  private var consumer: Task<Void, Never>?
  private var timer: Timer?
  private var wakeObserver: NSObjectProtocol?
  private let log = Logger(subsystem: "com.camp-sensors", category: "readings")

  init() {
    registry = MeterRegistry(
      store: FileSelectionStore(movesCorruptAside: true) { message in
        Logger(subsystem: "com.camp-sensors", category: "settings").error(
          "\(message, privacy: .public)")
      }
    )
  }

  var glance: GlanceViewModel {
    GlanceViewModel.make(
      userMeters: registry.userMeters,
      otherMeters: registry.otherMeters,
      availability: registry.availability,
      now: registry.now
    )
  }

  func start() {
    guard consumer == nil else { return }
    let scanner = self.scanner
    let registry = self.registry
    consumer = Task { @MainActor in
      for await event in scanner.events {
        switch event {
        case .availability(let availability):
          registry.setAvailability(availability)
        case .advertisement(let advertisement):
          guard let id = registry.ingest(advertisement), let reading = registry.reading(for: id)
          else {
            continue
          }
          let celsius = reading.temperature.converted(to: .celsius).value
          self.log.debug("\(id.description, privacy: .public) \(celsius, privacy: .public) C")
        }
      }
    }
    scanner.start()
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
      MainActor.assumeIsolated {
        registry.tick(Date())
      }
    }
    wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.didWakeNotification,
      object: nil,
      queue: .main
    ) { _ in
      scanner.restart()
    }
  }
}
