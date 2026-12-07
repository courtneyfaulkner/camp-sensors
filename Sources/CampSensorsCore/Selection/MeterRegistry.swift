import Foundation
import Observation

@MainActor
@Observable
public final class MeterRegistry {
  public static let otherListWindow: TimeInterval = 5 * 60

  public private(set) var settings: MeterSettings
  public private(set) var snapshots: [MeterID: MeterSnapshot] = [:]
  public var availability: BluetoothAvailability
  public var now: Date

  private let store: any SelectionStore
  private var assembler: ReadingAssembler

  public init(
    store: any SelectionStore,
    now: Date = Date(),
    availability: BluetoothAvailability = .starting,
    decode: @escaping @Sendable (Advertisement) -> DecodedBroadcast = OutdoorMeterDecoder.decode
  ) {
    self.store = store
    self.settings = store.load()
    self.now = now
    self.availability = availability
    self.assembler = ReadingAssembler(decode: decode)
  }

  @discardableResult
  public func ingest(_ advertisement: Advertisement) -> MeterID? {
    let changed = assembler.ingest(advertisement)
    snapshots = assembler.snapshots
    return changed
  }

  public func reading(for id: MeterID) -> Reading? {
    snapshots[id]?.reading
  }

  public func tick(_ now: Date) {
    self.now = now
  }

  public func setAvailability(_ availability: BluetoothAvailability) {
    self.availability = availability
  }

  public func select(_ id: MeterID) {
    guard !settings.selected.contains(id) else { return }
    settings.selected.append(id)
    store.save(settings)
  }

  public func deselect(_ id: MeterID) {
    settings.selected.removeAll { $0 == id }
    store.save(settings)
  }

  public func rename(_ id: MeterID, to rawName: String) {
    let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty {
      settings.names.removeValue(forKey: id)
    } else {
      settings.names[id] = trimmed
    }
    store.save(settings)
  }

  /// Gives `id` the role, or clears it when `role` is nil.
  /// A meter holds at most one role, and a role belongs to at most one meter.
  public func assign(role: PlaceRole?, to id: MeterID) {
    settings.roles = settings.roles.filter { $0.value != id }
    if let role {
      settings.roles[role] = id
    }
    store.save(settings)
  }

  public var userMeters: [UserMeter] {
    settings.selected.map { id in
      UserMeter(
        id: id,
        name: settings.names[id],
        role: settings.role(for: id),
        snapshot: snapshots[id]
      )
    }
  }

  public var otherMeters: [MeterSnapshot] {
    let selected = Set(settings.selected)
    return
      snapshots
      .values
      .filter { snapshot in
        guard !selected.contains(snapshot.id), snapshot.reading != nil,
          let heardAt = snapshot.heardAt
        else {
          return false
        }
        return now.timeIntervalSince(heardAt) < Self.otherListWindow
      }
      .sorted { lhs, rhs in
        let left = lhs.rssi ?? .min
        let right = rhs.rssi ?? .min
        if left != right { return left > right }
        return lhs.id.description < rhs.id.description
      }
  }
}
