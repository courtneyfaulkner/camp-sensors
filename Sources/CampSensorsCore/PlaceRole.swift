/// Which place a meter measures. At most one meter holds each role.
///
/// Inside is the sleeping space, whether that is a tent, a vehicle, or a cabin.
/// Outside is the air around it. The spread is Inside minus Outside.
public enum PlaceRole: String, Codable, Sendable, CodingKeyRepresentable, CaseIterable {
  case inside
  case outside

  public var title: String {
    switch self {
    case .inside: "Inside"
    case .outside: "Outside"
    }
  }

  public var codingKey: any CodingKey {
    AnyCodingKey(stringValue: rawValue)
  }

  /// `tent` is the previous name of the inside role, kept so an existing settings file still loads.
  public init?<K: CodingKey>(codingKey: K) {
    switch codingKey.stringValue {
    case "inside", "tent":
      self = .inside
    case "outside":
      self = .outside
    default:
      return nil
    }
  }
}
