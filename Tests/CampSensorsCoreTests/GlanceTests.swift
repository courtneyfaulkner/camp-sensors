import Foundation
import Testing

@testable import CampSensorsCore

private let now = Date(timeIntervalSince1970: 1_700_000_000)
private let fahrenheit54 = (54.0 - 32) * 5 / 9
private let tent = meterID("AA:BB:CC:DD:30:01")
private let outside = meterID("AA:BB:CC:DD:30:02")
private let other = meterID("AA:BB:CC:DD:EE:FF")

@Test func thermometerOnlyWhenNothingHasAReading() {
  let settings = MeterSettings(selected: [tent])
  let glance = glance(settings: settings, snapshots: [:])
  #expect(glance.showsThermometerOnly)
  #expect(glance.statusText.isEmpty)
  #expect(glance.rows.first?.temperature == "—")
}

@Test func statusItemUsesWholeDegreesInSelectionOrder() {
  var settings = MeterSettings(selected: [tent, outside])
  settings.roles[.inside] = tent
  settings.roles[.outside] = outside
  let glance = glance(
    settings: settings,
    snapshots: [
      tent: snapshot(tent, celsius: 15, at: now),
      outside: snapshot(outside, celsius: 5, at: now),
    ]
  )
  #expect(glance.statusText == "Inside 59° · Outside 41°")
  #expect(glance.rows.map(\.temperature) == ["59.0°F", "41.0°F"])
  #expect(glance.spread?.text == "+18°F")
  #expect(glance.spread?.isStale == false)
}

@Test func placeholderForASelectedMeterWithNoReading() {
  var settings = MeterSettings(selected: [tent, outside])
  settings.roles[.inside] = tent
  let glance = glance(settings: settings, snapshots: [tent: snapshot(tent, celsius: 15, at: now)])
  #expect(glance.segments.map(\.temperature) == ["59°", "—"])
}

@Test func staleMarkAppearsAtThirtySecondsButNotBefore() {
  var settings = MeterSettings(selected: [tent])
  settings.names[tent] = "Tent"
  let fresh = glance(
    settings: settings,
    snapshots: [tent: snapshot(tent, celsius: fahrenheit54, at: now.addingTimeInterval(-29))],
    now: now
  )
  let stale = glance(
    settings: settings,
    snapshots: [tent: snapshot(tent, celsius: fahrenheit54, at: now.addingTimeInterval(-30))],
    now: now
  )
  #expect(fresh.segments.first?.isStale == false)
  #expect(stale.segments.first?.temperature == "54°?")
  #expect(stale.rows.first?.temperature == "54.0°F")
  #expect(stale.rows.first?.isStale == true)
}

@Test func dewPointPlaceholderAtZeroHumidity() {
  var settings = MeterSettings(selected: [tent])
  settings.names[tent] = "Tent"
  let glance = glance(
    settings: settings,
    snapshots: [tent: snapshot(tent, celsius: 20, humidity: 0, at: now)]
  )
  #expect(glance.rows.first?.dewPoint == "—")
  #expect(glance.rows.first?.humidity == "0%")
}

@Test func spreadIsOmittedWhenARoleOrReadingIsMissingAndMarkedStale() {
  var missingRole = MeterSettings(selected: [tent])
  missingRole.roles[.inside] = tent
  let noOutside = glance(
    settings: missingRole, snapshots: [tent: snapshot(tent, celsius: 15, at: now)])
  #expect(noOutside.spread == nil)

  var both = MeterSettings(selected: [tent, outside])
  both.roles[.inside] = tent
  both.roles[.outside] = outside
  let noReading = glance(settings: both, snapshots: [tent: snapshot(tent, celsius: 15, at: now)])
  #expect(noReading.spread == nil)

  let stale = glance(
    settings: both,
    snapshots: [
      tent: snapshot(tent, celsius: 5, at: now.addingTimeInterval(-30)),
      outside: snapshot(outside, celsius: 10, at: now),
    ]
  )
  #expect(stale.spread?.text == "−9°F")
  #expect(stale.spread?.isStale == true)
}

@Test func unselectedMeterStaysOffTheStatusItemAndOnTheOtherList() {
  var settings = MeterSettings(selected: [tent])
  settings.roles[.inside] = tent
  let glance = GlanceViewModel.make(
    userMeters: [
      UserMeter(id: tent, name: nil, role: .inside, snapshot: snapshot(tent, celsius: 15, at: now))
    ],
    otherMeters: [snapshot(other, celsius: 5, at: now)],
    availability: .ready,
    now: now
  )
  #expect(glance.statusText == "Inside 59°")
  #expect(glance.others.map(\.shortID) == ["EE:FF"])
  #expect(glance.others.first?.temperature == "41.0°F")
}

@Test func accessibilityDescriptionNamesTheStaleReading() {
  var settings = MeterSettings(selected: [tent])
  settings.roles[.inside] = tent
  let glance = glance(
    settings: settings,
    snapshots: [tent: snapshot(tent, celsius: fahrenheit54, at: now.addingTimeInterval(-30))]
  )
  #expect(glance.accessibilityDescription == "Inside, 54 degrees Fahrenheit, stale")
}

@Test func unavailableBluetoothShowsAMessageAndNoTemperatures() {
  var settings = MeterSettings(selected: [tent])
  settings.roles[.inside] = tent
  let snapshots = [tent: snapshot(tent, celsius: 15, at: now)]
  let denied = glance(settings: settings, snapshots: snapshots, availability: .unauthorized)
  let off = glance(settings: settings, snapshots: snapshots, availability: .poweredOff)
  let unsupported = glance(settings: settings, snapshots: snapshots, availability: .unsupported)
  #expect(denied.availabilityMessage?.contains("System Settings") == true)
  #expect(off.availabilityMessage?.contains("Bluetooth is off") == true)
  #expect(unsupported.availabilityMessage?.contains("does not support") == true)
  for glance in [denied, off, unsupported] {
    #expect(glance.showsThermometerOnly)
    #expect(glance.rows.first?.temperature == "—")
    #expect(glance.spread == nil)
    #expect(glance.others.isEmpty)
  }
}

private func glance(
  settings: MeterSettings,
  snapshots: [MeterID: MeterSnapshot],
  availability: BluetoothAvailability = .ready,
  now: Date = now
) -> GlanceViewModel {
  let meters = settings.selected.map { id in
    UserMeter(
      id: id, name: settings.names[id], role: settings.role(for: id), snapshot: snapshots[id])
  }
  return GlanceViewModel.make(
    userMeters: meters,
    otherMeters: [],
    availability: availability,
    now: now
  )
}
