import Foundation

public protocol SelectionStore: Sendable {
  func load() -> MeterSettings
  func save(_ settings: MeterSettings)
}

public final class MemorySelectionStore: SelectionStore, @unchecked Sendable {
  private let lock = NSLock()
  private var settings: MeterSettings

  public init(settings: MeterSettings = MeterSettings()) {
    self.settings = settings
  }

  public func load() -> MeterSettings {
    lock.lock()
    defer { lock.unlock() }
    return settings
  }

  public func save(_ settings: MeterSettings) {
    lock.lock()
    defer { lock.unlock() }
    self.settings = settings
  }
}
