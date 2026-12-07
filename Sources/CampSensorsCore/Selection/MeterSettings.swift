import Foundation

public struct MeterSettings: Codable, Equatable, Sendable {
  public var version: Int
  public var selected: [MeterID]
  public var names: [MeterID: String]
  public var roles: [PlaceRole: MeterID]

  public init(
    version: Int = 1,
    selected: [MeterID] = [],
    names: [MeterID: String] = [:],
    roles: [PlaceRole: MeterID] = [:]
  ) {
    self.version = version
    self.selected = selected
    self.names = names
    self.roles = roles
  }

  public func role(for id: MeterID) -> PlaceRole? {
    roles.first { $0.value == id }?.key
  }
}

public struct UserMeter: Equatable, Sendable, Identifiable {
  public var id: MeterID
  public var name: String?
  public var role: PlaceRole?
  public var snapshot: MeterSnapshot?

  public init(id: MeterID, name: String?, role: PlaceRole?, snapshot: MeterSnapshot?) {
    self.id = id
    self.name = name
    self.role = role
    self.snapshot = snapshot
  }
}
