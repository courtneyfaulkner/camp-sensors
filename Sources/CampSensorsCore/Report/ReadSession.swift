import Foundation

public enum ReadExit: Int, Equatable, Sendable {
  case success = 0
  case incomplete = 1
  case unavailable = 2
}

public enum ReadDecision: Equatable, Sendable {
  case keepListening
  case finish(ReadExit)
}

public struct ReadRequest: Equatable, Sendable {
  public var selectedIDs: [MeterID]
  public var completeIDs: Set<MeterID>
  public var availability: BluetoothAvailability
  public var elapsed: TimeInterval
  public var timeout: TimeInterval
  public var verbose: Bool

  public init(
    selectedIDs: [MeterID],
    completeIDs: Set<MeterID>,
    availability: BluetoothAvailability,
    elapsed: TimeInterval,
    timeout: TimeInterval,
    verbose: Bool
  ) {
    self.selectedIDs = selectedIDs
    self.completeIDs = completeIDs
    self.availability = availability
    self.elapsed = elapsed
    self.timeout = timeout
    self.verbose = verbose
  }
}

public enum ReadSession {
  public static func decide(_ request: ReadRequest) -> ReadDecision {
    switch request.availability {
    case .unauthorized, .poweredOff, .unsupported:
      return .finish(.unavailable)
    case .starting:
      if request.elapsed >= request.timeout {
        return .finish(.unavailable)
      }
      return .keepListening
    case .ready:
      break
    }

    let pending = request.selectedIDs.filter { !request.completeIDs.contains($0) }
    if pending.isEmpty {
      if request.selectedIDs.isEmpty && request.verbose && request.elapsed < request.timeout {
        return .keepListening
      }
      return .finish(.success)
    }
    if request.elapsed >= request.timeout {
      return .finish(.incomplete)
    }
    return .keepListening
  }
}
