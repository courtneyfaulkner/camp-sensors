import Foundation

public enum DewPoint {
  /// Sonntag (1990) constants for the Magnus formula over water.
  public static let magnusA = 17.62
  public static let magnusB = 243.12

  /// Dew point in Celsius. Nil when humidity is 0, where the logarithm is undefined,
  /// or when humidity is outside 1...100.
  public static func celsius(
    temperature: Measurement<UnitTemperature>,
    relativeHumidity percent: Int
  ) -> Double? {
    guard (1...100).contains(percent) else { return nil }
    let celsius = temperature.converted(to: .celsius).value
    let gamma = log(Double(percent) / 100) + (magnusA * celsius) / (magnusB + celsius)
    return (magnusB * gamma) / (magnusA - gamma)
  }
}

public enum TemperatureSpread {
  /// Inside minus outside, in Fahrenheit degrees. The difference is converted from Celsius
  /// so the result is not shifted by 32.
  public static func fahrenheit(
    inside: Measurement<UnitTemperature>,
    outside: Measurement<UnitTemperature>
  ) -> Double {
    let deltaCelsius =
      inside.converted(to: .celsius).value - outside.converted(to: .celsius).value
    return deltaCelsius * 9 / 5
  }
}
