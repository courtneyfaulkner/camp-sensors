import Foundation

enum Formatting {
  static func fahrenheitValue(_ temperature: Measurement<UnitTemperature>) -> Double {
    temperature.converted(to: .fahrenheit).value
  }

  static func whole(_ value: Double) -> Int {
    Int(value.rounded())
  }

  static func oneDecimal(_ value: Double) -> Decimal {
    var source = Decimal(value)
    var rounded = Decimal()
    NSDecimalRound(&rounded, &source, 1, .plain)
    return rounded
  }

  static func oneDecimalNumber(_ value: Double) -> Double {
    (oneDecimal(value) as NSDecimalNumber).doubleValue
  }

  static func statusTemperature(_ temperature: Measurement<UnitTemperature>, stale: Bool) -> String
  {
    let degrees = whole(fahrenheitValue(temperature))
    return stale ? "\(degrees)°?" : "\(degrees)°"
  }

  static func panelTemperature(_ temperature: Measurement<UnitTemperature>) -> String {
    String(
      format: "%.1f°F", locale: Locale(identifier: "en_US_POSIX"), fahrenheitValue(temperature))
  }

  static func wholeDegrees(_ temperature: Measurement<UnitTemperature>) -> String {
    "\(whole(fahrenheitValue(temperature)))°F"
  }

  static func spreadText(_ fahrenheit: Double) -> String {
    let whole = whole(fahrenheit)
    if whole < 0 {
      return "−\(abs(whole))°F"
    }
    if whole > 0 {
      return "+\(whole)°F"
    }
    return "0°F"
  }

  static func heard(_ date: Date, now: Date) -> String {
    let age = now.timeIntervalSince(date)
    if age < 5 { return "now" }
    if age < 60 { return "\(Int(age)) s ago" }
    return "\(Int(age / 60)) min ago"
  }

  static func accessibility(label: String, temperature: Measurement<UnitTemperature>?, stale: Bool)
    -> String
  {
    guard let temperature else { return "\(label), no reading" }
    let degrees = whole(fahrenheitValue(temperature))
    let base = "\(label), \(degrees) degrees Fahrenheit"
    return stale ? "\(base), stale" : base
  }

  static let missing = "—"

  static func timestamp(_ date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    formatter.timeZone = TimeZone(identifier: "UTC")
    return formatter.string(from: date)
  }
}
