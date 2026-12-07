import Foundation

public struct GlanceViewModel: Equatable, Sendable {
  public var showsThermometerOnly: Bool
  public var segments: [StatusSegment]
  public var accessibilityDescription: String
  public var rows: [Row]
  public var spread: Spread?
  public var others: [OtherRow]
  public var availabilityMessage: String?

  public struct StatusSegment: Equatable, Sendable {
    public var label: String
    public var temperature: String
    public var isStale: Bool
  }

  public struct Row: Equatable, Sendable, Identifiable {
    public var id: MeterID
    public var label: String
    public var isUnnamed: Bool
    public var name: String?
    public var role: PlaceRole?
    public var temperature: String
    public var humidity: String
    public var battery: String
    public var dewPoint: String
    public var heard: String
    public var isStale: Bool
  }

  public struct Spread: Equatable, Sendable {
    public var text: String
    public var isStale: Bool
  }

  public struct OtherRow: Equatable, Sendable, Identifiable {
    public var id: MeterID
    public var shortID: String
    public var temperature: String
    public var heard: String
  }

  public var statusText: String {
    segments.map { "\($0.label) \($0.temperature)" }.joined(separator: " · ")
  }

  public static func make(
    userMeters: [UserMeter],
    otherMeters: [MeterSnapshot],
    availability: BluetoothAvailability,
    now: Date
  ) -> GlanceViewModel {
    let message = availabilityMessage(for: availability)
    let rows = userMeters.map { row(for: $0, now: now, showValues: availability == .ready) }
    let anyReading = availability == .ready && userMeters.contains { $0.snapshot?.reading != nil }
    let segments: [StatusSegment] =
      anyReading
      ? userMeters.map { segment(for: $0, now: now) }
      : []
    let spread = availability == .ready ? spread(for: userMeters, now: now) : nil
    let others: [OtherRow] =
      availability == .ready
      ? otherMeters.compactMap { other(for: $0, now: now) }
      : []
    let accessibility = accessibilityDescription(
      segments: segments,
      userMeters: userMeters,
      message: message,
      now: now,
      showValues: availability == .ready
    )
    return GlanceViewModel(
      showsThermometerOnly: segments.isEmpty,
      segments: segments,
      accessibilityDescription: accessibility,
      rows: rows,
      spread: spread,
      others: others,
      availabilityMessage: message
    )
  }

  private static func availabilityMessage(for availability: BluetoothAvailability) -> String? {
    switch availability {
    case .ready:
      nil
    case .starting:
      "Waiting for Bluetooth…"
    case .unauthorized:
      "Readings need Bluetooth permission. Allow Camp Sensors in System Settings › Privacy & Security › Bluetooth."
    case .poweredOff:
      "Bluetooth is off. Turn it on to see readings."
    case .unsupported:
      "This Mac does not support Bluetooth Low Energy, so readings are unavailable."
    }
  }

  private static func row(for meter: UserMeter, now: Date, showValues: Bool) -> Row {
    let label = MeterLabel.make(name: meter.name, role: meter.role, id: meter.id)
    let reading = showValues ? meter.snapshot?.reading : nil
    let stale = reading?.isStale(at: now) ?? false
    let dewPoint: String
    if let reading {
      if let celsius = DewPoint.celsius(
        temperature: reading.temperature,
        relativeHumidity: reading.humidityPercent
      ) {
        let fahrenheit = Measurement(value: celsius, unit: UnitTemperature.celsius)
        dewPoint = Formatting.wholeDegrees(fahrenheit)
      } else {
        dewPoint = Formatting.missing
      }
    } else {
      dewPoint = Formatting.missing
    }
    return Row(
      id: meter.id,
      label: label.text,
      isUnnamed: label.isUnnamed,
      name: meter.name,
      role: meter.role,
      temperature: reading.map { Formatting.panelTemperature($0.temperature) }
        ?? Formatting.missing,
      humidity: reading.map { "\($0.humidityPercent)%" } ?? Formatting.missing,
      battery: reading.map { "\($0.batteryPercent)%" } ?? Formatting.missing,
      dewPoint: dewPoint,
      heard: reading.map { Formatting.heard($0.heardAt, now: now) } ?? Formatting.missing,
      isStale: stale
    )
  }

  private static func segment(for meter: UserMeter, now: Date) -> StatusSegment {
    let label = MeterLabel.make(name: meter.name, role: meter.role, id: meter.id)
    guard let reading = meter.snapshot?.reading else {
      return StatusSegment(label: label.text, temperature: Formatting.missing, isStale: false)
    }
    let stale = reading.isStale(at: now)
    return StatusSegment(
      label: label.text,
      temperature: Formatting.statusTemperature(reading.temperature, stale: stale),
      isStale: stale
    )
  }

  private static func spread(for meters: [UserMeter], now: Date) -> Spread? {
    let inside = meters.first { $0.role == .inside }?.snapshot?.reading
    let outside = meters.first { $0.role == .outside }?.snapshot?.reading
    guard let inside, let outside else { return nil }
    let degrees = TemperatureSpread.fahrenheit(
      inside: inside.temperature, outside: outside.temperature)
    return Spread(
      text: Formatting.spreadText(degrees),
      isStale: inside.isStale(at: now) || outside.isStale(at: now)
    )
  }

  private static func other(for snapshot: MeterSnapshot, now: Date) -> OtherRow? {
    guard let reading = snapshot.reading else { return nil }
    return OtherRow(
      id: snapshot.id,
      shortID: snapshot.id.shortForm,
      temperature: Formatting.panelTemperature(reading.temperature),
      heard: Formatting.heard(reading.heardAt, now: now)
    )
  }

  private static func accessibilityDescription(
    segments: [StatusSegment],
    userMeters: [UserMeter],
    message: String?,
    now: Date,
    showValues: Bool
  ) -> String {
    if let message { return message }
    if segments.isEmpty { return "No temperatures" }
    return userMeters.map { meter in
      let label = MeterLabel.make(name: meter.name, role: meter.role, id: meter.id)
      let reading = showValues ? meter.snapshot?.reading : nil
      return Formatting.accessibility(
        label: label.text,
        temperature: reading?.temperature,
        stale: reading?.isStale(at: now) ?? false
      )
    }.joined(separator: ". ")
  }
}
