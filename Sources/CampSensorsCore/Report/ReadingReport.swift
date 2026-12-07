import Foundation

public struct SuccinctReadingReport: Equatable {
  public var schemaVersion: Int
  public var bluetooth: String
  public var meters: [SuccinctMeter]
  public var spreadF: Double?

  public struct SuccinctMeter: Equatable {
    public var label: String
    public var role: String?
    public var temperatureF: Double?
    public var humidityPercent: Int?
    public var dewPointF: Double?
    public var ageSeconds: Int?
  }
}

public struct VerboseReadingReport: Equatable {
  public var schemaVersion: Int
  public var bluetooth: String
  public var scannedAt: Date
  public var scanSeconds: Double
  public var settingsPath: String
  public var meters: [VerboseMeter]
  public var others: [VerboseMeter]
  public var spreadF: Double?

  public struct VerboseMeter: Equatable {
    public var label: String
    public var role: String?
    public var temperatureF: Double?
    public var humidityPercent: Int?
    public var dewPointF: Double?
    public var ageSeconds: Int?
    public var id: String
    public var shortId: String
    public var name: String?
    public var selected: Bool
    public var temperatureC: Double?
    public var batteryPercent: Int?
    public var dewPointC: Double?
    public var rssi: Int?
    public var heardAt: Date?
    public var rawManufacturerData: String?
    public var rawServiceData: String?
  }
}

public enum ReadingReport {
  public static let schemaVersion = 1

  public static func succinct(
    settings: MeterSettings,
    snapshots: [MeterID: MeterSnapshot],
    availability: BluetoothAvailability,
    now: Date
  ) -> SuccinctReadingReport {
    let built = assemble(settings: settings, snapshots: snapshots)
    return SuccinctReadingReport(
      schemaVersion: schemaVersion,
      bluetooth: bluetoothName(availability),
      meters: built.selected.map { succinctMeter($0, now: now) },
      spreadF: built.spreadF
    )
  }

  public static func verbose(
    settings: MeterSettings,
    snapshots: [MeterID: MeterSnapshot],
    availability: BluetoothAvailability,
    now: Date,
    scannedAt: Date,
    scanSeconds: Double,
    settingsPath: String
  ) -> VerboseReadingReport {
    let built = assemble(settings: settings, snapshots: snapshots)
    return VerboseReadingReport(
      schemaVersion: schemaVersion,
      bluetooth: bluetoothName(availability),
      scannedAt: scannedAt,
      scanSeconds: Formatting.oneDecimalNumber(scanSeconds),
      settingsPath: settingsPath,
      meters: built.selected.map { verboseMeter($0, selected: true, now: now) },
      others: built.others.map { verboseMeter($0, selected: false, now: now) },
      spreadF: built.spreadF
    )
  }

  public static func bluetoothName(_ availability: BluetoothAvailability) -> String {
    switch availability {
    case .ready: "ready"
    case .unauthorized: "unauthorized"
    case .poweredOff: "poweredOff"
    case .unsupported, .starting: "unsupported"
    }
  }

  private struct Fact {
    var id: MeterID
    var name: String?
    var role: PlaceRole?
    var snapshot: MeterSnapshot?
  }

  private struct Assembled {
    var selected: [Fact]
    var others: [Fact]
    var spreadF: Double?
  }

  private static func assemble(
    settings: MeterSettings,
    snapshots: [MeterID: MeterSnapshot]
  ) -> Assembled {
    let selected = settings.selected.map { id in
      Fact(
        id: id,
        name: settings.names[id],
        role: settings.role(for: id),
        snapshot: snapshots[id]
      )
    }
    let selectedIDs = Set(settings.selected)
    let others =
      snapshots
      .values
      .filter { !selectedIDs.contains($0.id) }
      .sorted { $0.id.description < $1.id.description }
      .map { snapshot in
        Fact(
          id: snapshot.id, name: settings.names[snapshot.id], role: settings.role(for: snapshot.id),
          snapshot: snapshot)
      }
    let spreadF = spread(settings: settings, snapshots: snapshots)
    return Assembled(selected: selected, others: others, spreadF: spreadF)
  }

  private static func spread(
    settings: MeterSettings,
    snapshots: [MeterID: MeterSnapshot]
  ) -> Double? {
    guard let insideID = settings.roles[.inside], let outsideID = settings.roles[.outside],
      let inside = snapshots[insideID]?.reading, let outside = snapshots[outsideID]?.reading
    else { return nil }
    return Formatting.oneDecimalNumber(
      TemperatureSpread.fahrenheit(inside: inside.temperature, outside: outside.temperature)
    )
  }

  private static func succinctMeter(_ fact: Fact, now: Date) -> SuccinctReadingReport.SuccinctMeter
  {
    let reading = fact.snapshot?.reading
    let dewPoint = reading.flatMap(dewPointPair)
    return SuccinctReadingReport.SuccinctMeter(
      label: MeterLabel.make(name: fact.name, role: fact.role, id: fact.id).text,
      role: fact.role?.rawValue,
      temperatureF: reading.map {
        Formatting.oneDecimalNumber(Formatting.fahrenheitValue($0.temperature))
      },
      humidityPercent: reading?.humidityPercent,
      dewPointF: dewPoint?.fahrenheit,
      ageSeconds: ageSeconds(since: reading?.heardAt, now: now)
    )
  }

  private static func verboseMeter(
    _ fact: Fact,
    selected: Bool,
    now: Date
  ) -> VerboseReadingReport.VerboseMeter {
    let reading = fact.snapshot?.reading
    let snapshot = fact.snapshot
    let dewPoint = reading.flatMap(dewPointPair)
    let heardAt = reading?.heardAt ?? snapshot?.heardAt
    return VerboseReadingReport.VerboseMeter(
      label: MeterLabel.make(name: fact.name, role: fact.role, id: fact.id).text,
      role: fact.role?.rawValue,
      temperatureF: reading.map {
        Formatting.oneDecimalNumber(Formatting.fahrenheitValue($0.temperature))
      },
      humidityPercent: reading?.humidityPercent ?? snapshot?.humidityPercent,
      dewPointF: dewPoint?.fahrenheit,
      ageSeconds: ageSeconds(since: heardAt, now: now),
      id: fact.id.description,
      shortId: fact.id.shortForm,
      name: fact.name,
      selected: selected,
      temperatureC: reading.map {
        Formatting.oneDecimalNumber($0.temperature.converted(to: .celsius).value)
      },
      batteryPercent: reading?.batteryPercent ?? snapshot?.batteryPercent,
      dewPointC: dewPoint?.celsius,
      rssi: reading?.rssi ?? snapshot?.rssi,
      heardAt: heardAt,
      rawManufacturerData: (reading?.rawManufacturerData ?? snapshot?.rawManufacturerData)?
        .hexString,
      rawServiceData: (reading?.rawServiceData ?? snapshot?.rawServiceData)?.hexString
    )
  }

  private static func ageSeconds(since heardAt: Date?, now: Date) -> Int? {
    guard let heardAt else { return nil }
    return max(0, Int(now.timeIntervalSince(heardAt).rounded(.down)))
  }

  private static func dewPointPair(_ reading: Reading) -> (celsius: Double, fahrenheit: Double)? {
    guard
      let celsius = DewPoint.celsius(
        temperature: reading.temperature,
        relativeHumidity: reading.humidityPercent
      )
    else { return nil }
    let fahrenheit = Measurement(value: celsius, unit: UnitTemperature.celsius)
      .converted(to: .fahrenheit)
      .value
    return (Formatting.oneDecimalNumber(celsius), Formatting.oneDecimalNumber(fahrenheit))
  }
}

extension Data {
  var hexString: String {
    map { String(format: "%02x", $0) }.joined()
  }
}
