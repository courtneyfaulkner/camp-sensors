# outdoor-meter-broadcast Specification

## Purpose

Hears SwitchBot Outdoor Meter broadcasts without connecting, identifies each meter stably, and keeps the latest temperature, humidity, battery, signal strength, and time heard for every meter in range.

## Requirements

### Requirement: Listen without connecting
The system SHALL obtain Outdoor Meter readings only from broadcast advertisements and scan responses, and SHALL NOT connect to a meter for any reason, including reading its onboard history log.

#### Scenario: A meter advertises in range
- **WHEN** an Outdoor Meter broadcasts while the Mac is awake and the app is running
- **THEN** the system updates that meter's latest reading without establishing a connection

#### Scenario: Several listeners can hear the same meter
- **WHEN** the app is listening and another device, such as a phone running the SwitchBot app, is also receiving the same broadcasts
- **THEN** the app still updates its readings and does not take exclusive access to the meter

#### Scenario: The onboard history is untouched
- **WHEN** the system has been updating readings from broadcasts
- **THEN** the meter has had no connection from this app and its stored history has not been read

### Requirement: Identify each meter stably
The system SHALL identify each Outdoor Meter by an identity derived from its broadcast that is the same every time the meter is heard on this Mac, including across app launches, and SHALL provide a short form of that identity a person can match against the meter.

#### Scenario: A meter is heard after a relaunch
- **WHEN** the app is relaunched and a previously heard meter broadcasts again
- **THEN** the system recognizes it as the same meter

#### Scenario: Two identical meters
- **WHEN** two Outdoor Meters of the same model are broadcasting
- **THEN** the system gives them different identities and different short forms

### Requirement: Keep one latest reading per meter
The system SHALL keep one latest reading per heard Outdoor Meter, consisting of temperature, relative humidity, battery level, the signal strength of the latest broadcast, and the time the temperature and humidity were last heard.

#### Scenario: A newer broadcast replaces the previous reading
- **WHEN** a meter that already has a reading broadcasts a newer temperature and humidity
- **THEN** that meter's reading takes the new values and its time heard moves forward

#### Scenario: Two meters stay distinct
- **WHEN** two Outdoor Meters are broadcasting
- **THEN** the system keeps a separate latest reading for each meter

### Requirement: Assemble readings from split broadcasts
The system SHALL combine the separate packets a meter broadcasts into one reading. A meter's first reading SHALL be published only once temperature, humidity, and battery have all been heard from that meter. After that, a packet carrying temperature and humidity SHALL update the reading using the most recent battery level, and a packet carrying only battery SHALL update the battery level without moving the time heard.

#### Scenario: The first packets are partial
- **WHEN** a meter has never produced a reading and has so far sent temperature and humidity but no battery
- **THEN** the system publishes no reading for that meter

#### Scenario: Battery arrives after temperature
- **WHEN** a meter that has sent temperature and humidity then sends its battery level
- **THEN** the system publishes a reading with all three values

#### Scenario: Temperature updates between battery reports
- **WHEN** a meter with a reading sends new temperature and humidity without a battery level
- **THEN** the reading shows the new temperature and humidity, the previous battery level, and a new time heard

#### Scenario: Battery updates alone
- **WHEN** a meter with a reading sends only a new battery level
- **THEN** the reading shows the new battery level and its time heard is unchanged

#### Scenario: Service data arrives before manufacturer data
- **WHEN** a peripheral sends battery service data before its first manufacturer data packet names the meter
- **THEN** the system holds the pending battery for that peripheral and publishes a complete reading once manufacturer data arrives

### Requirement: Decode the full temperature range
The system SHALL decode temperatures below 0 °C as negative values and SHALL keep the 0.1 °C resolution the broadcast carries until display.

#### Scenario: Below freezing
- **WHEN** a meter broadcasts a temperature below 0 °C
- **THEN** the reading holds that negative temperature

### Requirement: Route each broadcast to the handler that owns it
The system SHALL try registered broadcast handlers in order. A handler SHALL say which advertisements it owns. The first handler that owns an advertisement and returns a reading SHALL be the one whose values are kept. Adding support for another meter SHALL mean appending one handler, with no plugin loader.

#### Scenario: A later handler owns the packet
- **WHEN** an advertisement is owned by a later handler and earlier handlers do not return a reading for it
- **THEN** the system keeps that later handler's reading

#### Scenario: No handler owns the packet
- **WHEN** a Bluetooth device advertises and no handler owns the advertisement
- **THEN** the system does not create a meter or a reading for it

### Requirement: Ignore broadcasts that are not valid readings
The system SHALL ignore payloads that a handler owns but cannot decode, that use an unsupported device type, that represent the zero-reading no-sample sentinel (0 °C and 0 % humidity), or that decode to values outside the meter's range, and SHALL leave any previous reading unchanged.

#### Scenario: A malformed payload arrives
- **WHEN** a meter with a reading sends a payload that is too short or decodes to humidity above 100 percent or battery above 100 percent
- **THEN** the system keeps that meter's previous reading unchanged

#### Scenario: An unsupported device type arrives
- **WHEN** a SwitchBot indoor Meter advertises with a device type other than the W3400010 types (`0x77` or `0x57`)
- **THEN** the decoder rejects the payload and creates no reading

#### Scenario: A no-sample sentinel arrives
- **WHEN** a meter advertises 0 °C and 0 percent humidity
- **THEN** the system ignores the payload and leaves any previous reading unchanged
