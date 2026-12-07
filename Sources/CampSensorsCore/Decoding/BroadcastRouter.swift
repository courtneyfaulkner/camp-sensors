import Foundation

/// One meter's advertisement parser.
///
/// `matches` is true for packets this device sends, including ones that do not
/// decode yet. `decode` returns `.empty` when the packet is not a reading.
/// To support another meter, append a handler to `BroadcastRouter.handlers`.
public struct BroadcastHandler: Sendable {
  public var name: String
  public var matches: @Sendable (Advertisement) -> Bool
  public var decode: @Sendable (Advertisement) -> DecodedBroadcast

  public init(
    name: String,
    matches: @escaping @Sendable (Advertisement) -> Bool,
    decode: @escaping @Sendable (Advertisement) -> DecodedBroadcast
  ) {
    self.name = name
    self.matches = matches
    self.decode = decode
  }
}

public enum BroadcastRouter {
  /// Tried in order. The first handler that matches and returns a reading owns the packet.
  public static let handlers: [BroadcastHandler] = [
    BroadcastHandler(
      name: "SwitchBot Indoor/Outdoor Thermo-Hygrometer (W3400010)",
      matches: { $0.isSwitchBot },
      decode: OutdoorMeterDecoder.decode
    )
  ]

  public static func matches(_ advertisement: Advertisement) -> Bool {
    matches(advertisement, using: handlers)
  }

  public static func matches(
    _ advertisement: Advertisement,
    using handlers: [BroadcastHandler]
  ) -> Bool {
    handlers.contains { $0.matches(advertisement) }
  }

  public static func decode(_ advertisement: Advertisement) -> DecodedBroadcast {
    decode(advertisement, using: handlers)
  }

  public static func decode(
    _ advertisement: Advertisement,
    using handlers: [BroadcastHandler]
  ) -> DecodedBroadcast {
    for handler in handlers where handler.matches(advertisement) {
      let decoded = handler.decode(advertisement)
      if !decoded.isEmpty { return decoded }
    }
    return .empty
  }
}
