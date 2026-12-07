public struct MeterLabel: Equatable, Sendable {
  public var text: String
  public var isUnnamed: Bool

  public static func make(name: String?, role: PlaceRole?, id: MeterID) -> MeterLabel {
    if let name, !name.isEmpty {
      return MeterLabel(text: name, isUnnamed: false)
    }
    if let role {
      return MeterLabel(text: role.title, isUnnamed: false)
    }
    return MeterLabel(text: "Meter \(id.shortForm)", isUnnamed: true)
  }
}
