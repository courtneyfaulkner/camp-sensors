import Foundation

/// The MAC address a SwitchBot Outdoor Meter puts in its manufacturer data.
public struct MeterID: Hashable, Sendable, Codable, CodingKeyRepresentable, CustomStringConvertible,
  Identifiable
{
  public let raw: Data

  public init?(raw: Data) {
    guard raw.count == 6 else { return nil }
    self.raw = raw
  }

  public init?(hex: String) {
    let cleaned =
      hex
      .replacingOccurrences(of: ":", with: "")
      .replacingOccurrences(of: "-", with: "")
    guard cleaned.count == 12 else { return nil }
    var bytes = Data()
    bytes.reserveCapacity(6)
    var index = cleaned.startIndex
    for _ in 0..<6 {
      let next = cleaned.index(index, offsetBy: 2)
      guard let byte = UInt8(cleaned[index..<next], radix: 16) else { return nil }
      bytes.append(byte)
      index = next
    }
    self.raw = bytes
  }

  public var id: MeterID { self }

  /// `AA:BB:CC:DD:EE:FF`
  public var description: String {
    raw.map { String(format: "%02X", $0) }.joined(separator: ":")
  }

  /// The last two bytes, `EE:FF`, which a person can match against the SwitchBot app.
  public var shortForm: String {
    raw.suffix(2).map { String(format: "%02X", $0) }.joined(separator: ":")
  }

  public var codingKey: any CodingKey {
    AnyCodingKey(stringValue: description)
  }

  public init?<K: CodingKey>(codingKey: K) {
    self.init(hex: codingKey.stringValue)
  }

  public init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    let hex = try container.decode(String.self)
    guard let id = MeterID(hex: hex) else {
      throw DecodingError.dataCorruptedError(
        in: container,
        debugDescription: "Expected a 6-byte MAC address."
      )
    }
    self = id
  }

  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(description)
  }
}
