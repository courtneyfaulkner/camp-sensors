import Foundation

/// Decodes SwitchBot Indoor/Outdoor Thermo-Hygrometer (model W3400010) advertisements.
///
/// Service types `0x77` (`w`) and `0x57` (`W`) use the WoSensorTHO layout.
/// CoreBluetooth's manufacturer data includes company id `0x0969`. Temperature
/// and humidity are bytes 10...12 of that buffer. The indoor Meter (`T` / `t`)
/// is a different device and is rejected.
public enum OutdoorMeterDecoder {
  /// `w` and `W`, the indoor/outdoor thermo-hygrometer.
  private static let deviceTypes: Set<UInt8> = [0x77, 0x57]

  public static func decode(_ advertisement: Advertisement) -> DecodedBroadcast {
    var decoded = DecodedBroadcast()
    if let data = advertisement.switchBotManufacturerData, let climate = climate(from: data) {
      decoded.meterID = climate.id
      decoded.temperatureCelsius = climate.celsius
      decoded.humidityPercent = climate.humidity
      decoded.manufacturerData = data
    }
    if let data = advertisement.switchBotServiceData, let battery = battery(from: data) {
      decoded.batteryPercent = battery
      decoded.serviceData = data
    }
    return decoded.isEmpty ? .empty : decoded
  }

  private static func climate(from data: Data) -> (id: MeterID, celsius: Double, humidity: Int)? {
    guard data.count >= 13, let id = MeterID(raw: data.subdata(in: 2..<8)) else { return nil }
    let fraction = Double(data[10] & 0x0F) / 10
    let positive = (data[11] & 0x80) != 0
    let magnitude = Double(data[11] & 0x7F) + fraction
    let celsius = positive ? magnitude : -magnitude
    let humidity = Int(data[12] & 0x7F)
    guard humidity <= 100 else { return nil }
    // A zero reading is how the W3400010 advertises "no sample yet".
    guard celsius != 0 || humidity != 0 else { return nil }
    return (id, celsius, humidity)
  }

  private static func battery(from data: Data) -> Int? {
    guard data.count >= 3, deviceTypes.contains(data[0] & 0x7F) else { return nil }
    let percent = Int(data[2] & 0x7F)
    guard percent <= 100 else { return nil }
    return percent
  }
}
