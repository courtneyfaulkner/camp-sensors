# Design

## Context

Greenfield repository. See proposal.md for why this exists. The behavior contract is `outdoor-meter-broadcast`, `selected-meters`, `menu-bar-glance`, and `cli-readings`.

A Mac sits awake beside where someone is sleeping, in a tent or a vehicle. SwitchBot Indoor/Outdoor Thermo-Hygrometers (model W3400010, also called the Outdoor Meter or WoSensorTHO) broadcast about every 4 seconds. Temperature and humidity are in the manufacturer data (company id `0x0969`), preceded by the meter's MAC address. Device type and battery are in the service data (UUID `0xFD3D`), which often arrives in the scan response rather than the primary advertisement. The indoor Meter (WoSensorTH) uses a different device type and a different byte map, and this decoder does not accept it.

macOS does not expose Bluetooth MAC addresses. CoreBluetooth identifies a peripheral by a UUID that it generates for this Mac. That shapes how meters are identified below.

## Goals / Non-Goals

**Goals:**

- One menu bar app and one `camp-sensors` CLI that share every piece of logic except their user interfaces.
- Decoding, reading assembly, selection, glance formatting, and CLI output are all unit-tested without Bluetooth hardware.
- A decoder that is a pure function from bytes to values, locked to fixtures from a W3400010.
- A reading model that knows nothing about Bluetooth, so a later surface or device does not need to learn about advertisements.
- Code that compiles cleanly in the Swift 6 language mode with strict concurrency checking, and passes `swift format lint`.

**Non-Goals:**

- Widgets, a main window, launch at login, other phones, GATT history, and other camping hardware.
- A plugin loader, package of adapters, or runtime discovery of decoders. A new meter is one handler appended to a list.
- iCloud, accounts, or a relay between devices.
- Localization beyond English, and a Celsius display option in the menu bar.
- Changing selections, names, or roles from the CLI, and a long-running CLI mode other than `capture`.
- App Store distribution.

## Decisions

### One Swift package builds everything

```
Package.swift
Sources/
  CampSensorsCore/        library, imports Foundation only
    Decoding/             BroadcastRouter, OutdoorMeterDecoder, raw payload types
    Readings/             MeterID, Reading, ReadingAssembler, DewPoint, staleness
    Selection/            MeterSettings, SelectionStore, FileSelectionStore, MeterRegistry
    Glance/               GlanceViewModel and its display structs
    Report/               ReadingReport (CLI JSON) and CaptureRecord
  CampSensorsBluetooth/   library, the only target that imports CoreBluetooth
  CampSensorsApp/         executable, SwiftUI menu bar app
  CampSensorsCLI/         executable product `camp-sensors`, uses swift-argument-parser
Tests/
  CampSensorsCoreTests/
    Fixtures/             captured advertisements as JSON
Support/
  App/Info.plist          bundle Info.plist for the app
  App/AppIcon.png         1024 source for the Finder icon
  CLI/Info.plist          embedded into the CLI binary
scripts/
  build-app.sh            wraps the release app executable into Camp Sensors.app
  build-dmg.sh            packs that app and the CLI into a disk image
Makefile                  test, lint, app, cli, install, dmg
.swift-format
```

Swift Package Manager builds the library, the app, and the CLI from one manifest, with no generated Xcode project to keep in sync. Xcode can open `Package.swift` directly for editing and debugging.

The alternatives were XcodeGen, which generates an Xcode project from YAML, and a hand-maintained `.xcodeproj`. XcodeGen adds a tool to install and a generated project for what is mostly a package plus a CLI. A hand-maintained project file is large, machine-written, and hard to review. Neither is needed: a menu bar agent has no asset catalog, storyboard, or extension that requires an Xcode app target.

`scripts/build-app.sh` runs `swift build -c release --product CampSensorsApp`, creates `build/Camp Sensors.app/Contents/{MacOS,Resources,Info.plist}`, copies in the executable and `Support/App/Info.plist`, builds `AppIcon.icns` from `Support/App/AppIcon.png`, and signs the bundle with `codesign --force --sign "${CODESIGN_IDENTITY:--}"`, which is ad-hoc unless an identity is given. `scripts/build-dmg.sh` puts that app, the `camp-sensors` binary, and a link to `/Applications` in `build/Camp Sensors.dmg`. `make install` copies the app to `~/Applications` and the CLI to `$(PREFIX)/bin`, with `PREFIX` defaulting to `~/.local`.

Builds work with only the Command Line Tools. Running tests requires full Xcode 16 or later, because the Command Line Tools ship neither Swift Testing nor XCTest.

### Native Swift menu bar app, macOS 14 or later

A SwiftUI app using `MenuBarExtra` owns the Bluetooth scan for as long as it is running. `LSUIElement` in its Info.plist hides the Dock icon. WidgetKit cannot scan, so a widget cannot be the first surface. macOS 14 is the minimum so the app can use the Observation framework (`@Observable`).

The `MenuBarExtra` uses the `.window` style, which opens a panel instead of a standard menu. A standard menu cannot host a text field, and the panel needs one for naming a meter. Deselect, nearby meters, and Quit are full-width menu rows: 13-point text with the system menu highlight on hover. Inside, Outside, and No role sit on one line, each cell an equal share of the panel width, with the selected cell filled in the system menu-highlight color. There are no bordered buttons or segmented controls. The panel contains, top to bottom: the Bluetooth status message when there is one, the selected meters with detail, a plain name field, the role line, Deselect, the spread, the other meters as rows that select on click, and Quit.

The status item label is a `Text` built from the glance view model, for example `Inside 54° · Outside 41°`. A stale temperature is shown with a trailing `?` (for example `41°?`) and is secondary-colored where the menu bar allows it. With nothing to show, the label is the SF Symbol `thermometer.medium`.

Alternatives considered: a Python scanner is a faster experiment and a worse daily glance; Electron adds a runtime for two numbers; a widget-first app cannot hear the meters; the `.menu` style cannot edit names in place.

### Identity: the MAC from the manufacturer data

Each meter's durable identity, `MeterID`, is the 6-byte MAC address that SwitchBot places at the start of the manufacturer data payload, after the company id. Its string form is `AA:BB:CC:DD:EE:FF`, and its short form is the last two bytes, for example `EE:FF`, which the user can match against the MAC shown in the SwitchBot app. Persistence is keyed by this value.

The CoreBluetooth peripheral UUID is used only to join packets from the same meter during a session, because the service data packet does not carry the MAC. It is never persisted. Captured broadcasts confirm the manufacturer data carries the MAC, so that is the identity. A peripheral-UUID fallback was rejected: CoreBluetooth's UUID differs between the app and the CLI, and the two would then disagree about which meter is which.

### Scanning: one shared scanner, discover everything, never connect

`CampSensorsBluetooth` exposes a `BluetoothScanner` that both executables use. It produces an `AsyncStream<ScannerEvent>`, where an event is either an availability change or an `Advertisement`, and it has `start()`, `stop()`, and `restart()`.

The scanner calls `scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])` when the central manager reports `.poweredOn`. Duplicates must be allowed, or CoreBluetooth reports each meter roughly once and readings never update. The service filter is `nil` because the Outdoor Meter's primary advertisement may not list `0xFD3D` as a service, and a filtered scan would then miss it. Every discovery becomes a plain `Advertisement` value (peripheral UUID, manufacturer data, service data keyed by UUID string, RSSI, timestamp), and the core discards anything that does not decode as an Outdoor Meter.

macOS does not let apps choose between active and passive scanning. CoreBluetooth scans actively for a foreground process, which is what delivers scan responses. Nothing calls `connect`. Task 4.2 checks this with a search of the source.

The scanner maps the manager's state to a core `BluetoothAvailability` enum: `.starting`, `.ready`, `.unauthorized` (denied or restricted), `.poweredOff`, and `.unsupported`. The app restarts the scan on `NSWorkspace.didWakeNotification`; that observer lives in the app target because the CLI does not need it.

CoreBluetooth calls its delegate on a private serial queue. The scanner converts each discovery to a `Sendable` `Advertisement` there and yields it to the stream, so no CoreBluetooth type crosses an actor boundary. The app consumes the stream on the main actor. The CLI consumes it in an async command.

### Capture, then a pure decoder

The first Bluetooth task builds `camp-sensors capture`, which prints one `CaptureRecord` per advertisement as a line of JSON. The capture is checked against the meters' displays and saved as fixtures:

```json
{
  "meter": "tent",
  "capturedAt": "2026-10-10T21:04:00Z",
  "manufacturerData": "6909...",
  "serviceDataFD3D": "7700e4",
  "display": { "temperatureC": 12.3, "humidityPercent": 81, "batteryPercent": 100 },
  "note": "Read from the meter's LCD at capture time"
}
```

`capture` records every advertisement a handler owns and fills decoded fields from `BroadcastRouter`. Fields stay null when the packet does not decode. The command stays in the CLI so a new meter's bytes can be recorded before its decoder is finished.

`BroadcastRouter.handlers` is the list of broadcast parsers, tried in order. Each handler says which advertisements it owns and returns an empty result for a packet that is not a reading. The first handler that returns a reading owns the packet. `capture` records every advertisement some handler owns, so a new meter's bytes show up before its decoder is finished. The W3400010 handler is `OutdoorMeterDecoder`. Adding another meter is a `BroadcastHandler` appended to that list: a `matches` check, usually the company id, and a `decode` function. There is no loader and no registration API beyond the list.

`OutdoorMeterDecoder` returns an empty result for anything that is not a valid W3400010 payload: wrong company id, a device type other than `0x77` or `0x57`, a truncated payload, humidity above 100, or battery above 100. CoreBluetooth's manufacturer data includes the company id. The MAC is bytes 2..<8. Byte 10's low nibble is tenths of a degree. Byte 11 bit 7 set means positive, and bits 0...6 are the integer Celsius. Byte 12 bits 0...6 are humidity. Service data byte 0 masked with `0x7F` is the device type, and battery is byte 2 masked with `0x7F`. A reading of 0 °C and 0 % humidity is ignored as a no-sample sentinel. A synthetic fixture covers a negative temperature. This is the published WoSensorTHO map, locked to captured broadcasts, not a guess at the indoor Meter's layout.

Temperature is stored as a `Measurement<UnitTemperature>` in Celsius, because that is what the broadcast carries at 0.1° resolution, and converted to Fahrenheit only when formatted for output. Humidity and battery are stored as integer percents.

### Assembling a reading from split packets

`ReadingAssembler` is a value type that takes `Advertisement`s and returns the `MeterID` whose reading changed, if any. It keeps:

- the most recent `MeterID` decoded for each peripheral UUID, so that a service data packet can be attributed to its meter;
- for each `MeterID`, the latest temperature and humidity with their time, the latest battery, the latest RSSI, and the latest raw manufacturer data and service data for verbose CLI output.

It publishes a `Reading` for a meter once temperature, humidity, and battery are all known. After that, temperature and humidity packets update the reading and its `heardAt`. Battery-only packets update the battery and leave `heardAt` alone, so freshness always describes the temperature. A service data packet from a peripheral whose `MeterID` is not yet known is held until the manufacturer data names it. Invalid packets change nothing.

### Dew point and spread are computed

Dew point is not broadcast. `DewPoint.celsius(temperature:relativeHumidity:)` uses the Magnus formula over water with the Sonntag (1990) constants, a = 17.62 and b = 243.12 °C. It returns `nil` when humidity is 0, where the logarithm is undefined. A pinned test checks that 20.0 °C at 50 % gives 9.26 °C to two decimals.

The spread is the Inside meter's temperature minus the Outside meter's temperature. Inside is the sleeping space: a tent, a vehicle, or a cabin. Outside is the air around it. An older settings file may still say `tent` for that role; loading it treats `tent` as `inside`, and the next save writes `inside`. It is computed as a Celsius difference and multiplied by 9/5. Converting each value to Fahrenheit and subtracting gives the same result, but converting the difference as if it were a temperature would wrongly add 32, so there is a test for it.

### Mine and other: settings in a shared file, keyed by MeterID

The user's choices are one `Codable` value:

```swift
struct MeterSettings: Codable, Equatable {
    var version = 1
    var selected: [MeterID]          // ordered by selection
    var names: [MeterID: String]     // trimmed, never empty
    var roles: [PlaceRole: MeterID]  // .inside, .outside; at most one meter per role by construction
}
```

Keying roles by role makes "at most one meter per role" impossible to violate. Names and roles survive deselection because they are stored separately from `selected`. `MeterID` and `PlaceRole` conform to `CodingKeyRepresentable` so both dictionaries encode as JSON objects rather than flat arrays.

`SelectionStore` is a protocol with `load() -> MeterSettings` and `save(_:)`. `FileSelectionStore` reads and writes `~/Library/Application Support/CampSensors/settings.json`, writing atomically so a reader never sees a half-written file. The app and the CLI both use it; only the app saves. A missing file loads as empty settings. An unreadable file is logged and loads as empty settings; the app first moves it aside to `settings.corrupt.json` so the user's data is not silently overwritten, and the CLI leaves it alone. Tests use an in-memory store and a temporary-directory file store.

The app is not sandboxed. A sandboxed app's files live in its private container, and sharing them with a CLI cleanly needs an app group, which needs a paid developer signing identity. An unsandboxed app with a plain settings file lets the app and the CLI share selections without that account.

`MeterRegistry` is the `@MainActor @Observable` model the app reads. It owns the `ReadingAssembler`, the `MeterSettings`, the `SelectionStore`, and the current `BluetoothAvailability`, and exposes the user's meters and the other meters. Every settings mutation goes through a registry method (`select`, `deselect`, `rename`, `assign(role:to:)`) that saves immediately. The other list is derived, never stored: unselected meters with a reading heard within the last 5 minutes, ordered by RSSI with the strongest first.

### Stale is a function of time, driven by an injected clock

`Reading.isStale(at now: Date) -> Bool` returns true when `now.timeIntervalSince(heardAt) >= 30`. The threshold is a named constant. Nothing stores a stale flag.

Because staleness changes with no new data, the registry holds a `now` value that a 1-second timer advances on the main actor, and the glance view model reads it. That puts the stale mark on screen within about a second of the threshold even when no meter is broadcasting. Core types take `now` as a parameter, or a `() -> Date` closure where they need the current time, so tests control time and never sleep.

Freshness is wall-clock time (`Date`), which is also what "heard 12 s ago" and the CLI's `heardAt` need. A clock change can show a reading as briefly stale or fresh, which is acceptable here.

### The glance view model formats everything for the app

`GlanceViewModel` is a pure function from registry state and `now` to display structs: the status item text and its accessibility description, one row per selected meter, the spread, the other list, and the availability message. Views only lay these out. That keeps formatting rules (labels, whole versus one-decimal degrees, placeholders, stale marks) in unit tests instead of SwiftUI previews.

Formatting:

- Status item temperatures are whole °F. Panel temperatures are °F to one decimal, which matches the broadcast's 0.18 °F resolution.
- Humidity and battery are whole percents. Dew point is whole °F.
- The spread is signed whole °F, for example `+18°F` or `−9°F`.
- A missing value is `—`.
- Time since heard reads `now`, `12 s ago`, or `4 min ago`.
- A meter's label is its name, else its role's title, else `Meter EE:FF`, marked as unnamed.

The label rule is a function in `CampSensorsCore` used by both the glance and the CLI, so the two always agree.

### The CLI: a thin command over the same core

`camp-sensors` uses swift-argument-parser, Apple's package for Swift command-line tools, which provides subcommands, typed options, help text, and usage-error exit codes. `read` is the default subcommand; `capture` is the other.

`ReadSession` in `CampSensorsCore` decides whether to keep listening and which exit code applies, from the settings, assembler state, availability, elapsed time, timeout, and verbosity. The command only runs that loop, so the wait and exit-code rules are tested without Bluetooth. It stops as soon as every selected meter has a reading. With nothing selected it stops at once, unless `--verbose` asks for nearby meters, in which case it listens for the full timeout. If the scanner is still `.starting` when the timeout passes, the result is `unsupported`. The command then builds a `ReadingReport` and encodes it.

`ReadingReport` is a pair of `Codable` structs in `CampSensorsCore`, one per verbosity, built by a pure function from settings, assembler state, availability, scan timing, and `now`. Golden-file tests pin both forms. Encoding uses `JSONEncoder` with `.sortedKeys`, ISO 8601 dates, and `.prettyPrinted` when `isatty(STDOUT_FILENO)` is true and `--compact` is not given. Numbers are rounded before encoding: Fahrenheit and Celsius values to one decimal, percents and RSSI as integers, `ageSeconds` as an integer. Absent values encode as explicit `null` rather than missing keys, so scripts can rely on every key being present.

Succinct output, the default:

```json
{
  "bluetooth" : "ready",
  "meters" : [
    { "ageSeconds" : 2, "dewPointF" : 48.6, "humidityPercent" : 81, "label" : "Inside", "role" : "inside", "temperatureF" : 54.3 },
    { "ageSeconds" : 3, "dewPointF" : 38.5, "humidityPercent" : 92, "label" : "Outside", "role" : "outside", "temperatureF" : 40.6 }
  ],
  "schemaVersion" : 1,
  "spreadF" : 13.7
}
```

Verbose output, with `--verbose`, adds top-level `scannedAt`, `scanSeconds`, `settingsPath`, and `others`, and adds to every meter:

```json
{
  "ageSeconds" : 2, "batteryPercent" : 100, "dewPointC" : 9.2, "dewPointF" : 48.6,
  "heardAt" : "2026-10-10T02:14:07Z", "humidityPercent" : 81, "id" : "AA:BB:CC:DD:EE:FF",
  "label" : "Inside", "name" : null, "raw" : { "manufacturerData" : "6909…", "serviceData" : "7700e4" },
  "role" : "inside", "rssi" : -61, "selected" : true, "shortId" : "EE:FF",
  "temperatureC" : 12.4, "temperatureF" : 54.3
}
```

Exit codes are an `enum` in the CLI target: 0 success, 1 a selected meter not heard, 2 Bluetooth unavailable, 64 usage error. The one-line explanations for codes 1 and 2 go to standard error so standard output is always parseable JSON.

`capture` prints one `CaptureRecord` per line (`time`, `peripheral`, `rssi`, `manufacturerData`, `serviceData`, `decoded`) for advertisements with company id `0x0969` or service data `0xFD3D`, flushing after each line so it can be piped to `tee` or `jq` live. It stops on Ctrl-C or after `--duration`.

### Domain types do not import Bluetooth

`MeterID`, `Reading`, `PlaceRole`, `MeterSettings`, `DewPoint`, `ReadingAssembler`, `MeterRegistry`, `GlanceViewModel`, and `ReadingReport` are plain Swift in `CampSensorsCore`. `Advertisement` is a plain value made of `Data`, strings, and numbers. `BluetoothScanner` is the only type that imports CoreBluetooth. `ReadingAssembler` takes the decode function as a parameter so tests can inject packets. The app and the CLI call `BroadcastRouter.decode`, which walks `BroadcastRouter.handlers`. The reading model does not know about advertisements.

### Permissions

The app's Info.plist sets `NSBluetoothAlwaysUsageDescription` to "Camp Sensors listens for your SwitchBot Outdoor Meters' broadcasts to show their temperature and humidity." Missing permission is a sentence in the panel that points to System Settings › Privacy & Security › Bluetooth, and no temperatures.

A command-line binary has no bundle, and macOS terminates a process that touches CoreBluetooth without a usage description. The CLI therefore embeds `Support/CLI/Info.plist` into its binary with the linker flags `-sectcreate __TEXT __info_plist`, declared as `unsafeFlags` in `Package.swift`. That is allowed because this is a root package. macOS attributes the CLI's Bluetooth use to the terminal app that launched it, so the first run prompts for Terminal, iTerm, or Cursor, and the CLI's denied-permission message names that.

### Code quality

- The Swift 6 language mode with complete concurrency checking is on for every target, and warnings are treated as errors.
- Model types are value types unless they need identity. `MeterRegistry` and `BluetoothScanner` are the only reference types with state.
- Errors that can occur in normal use, such as unreadable settings or a malformed payload, are handled and logged with `os.Logger` (subsystem `com.camp-sensors`, one category per area). Force unwraps and `try!` are not allowed outside tests.
- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`). Each spec scenario that can be checked without hardware has a test named after it.
- swift-argument-parser is the only third-party dependency, pinned to a minor version in `Package.swift`.
- `swift format lint --strict --recursive Sources Tests` passes, using a checked-in `.swift-format` configuration. `make lint` runs it.

## Risks / Trade-offs

- [Published byte maps disagree] → The W3400010 layout used here is the published WoSensorTHO map, locked to fixtures. Comparing a decoded reading with the number on a meter LCD is still open. A wrong scale would show confident bad temperatures until that check.
- [Identity has to be the same for the app and the CLI] → The MAC in the manufacturer data is the identity. The peripheral UUID only joins packets during a session, because that UUID differs between the two processes.
- [The outside meter is on the other side of the tent fly] → Show the last reading as stale. Do not smooth over gaps.
- [Sleep stops the scan] → Spec behavior: the last readings stay up and go stale, and the scan restarts on wake. No background mode.
- [Status item width] → Only labels and whole-degree temperatures for selected meters appear in the status item. Detail and the other list live in the panel. Short names are the user's lever.
- [Someone else's meter is in range] → It stays on the other list until the user selects it, and drops off after 5 minutes of silence. The app still decodes it, or the list could not show a temperature.
- [An unfiltered scan with duplicates] → It processes every advertisement in range, which is a few hundred small callbacks a minute at a campsite. That is negligible on an open laptop. No duty cycling in v1.
- [A per-second timer] → It redraws a short label once a second while the app runs. If profiling shows a cost, the timer can stop when no selected meter is within a few seconds of going stale.
- [Ad-hoc signing and Bluetooth permission] → macOS ties the app's Bluetooth permission to its code signature, and an ad-hoc signature changes with every build, so a rebuilt app may ask for permission again. Setting `CODESIGN_IDENTITY` to a local development certificate avoids that. The CLI is unaffected because its permission belongs to the terminal app.
- [The CLI takes a few seconds] → It has to hear each meter's battery packet before it can report, which can take several broadcast intervals. `--timeout` bounds the wait, and it returns as soon as every selected meter is complete.
- [`unsafeFlags` for the embedded Info.plist] → This only works in a root package, so the CLI target cannot be consumed as a dependency by another package. That is fine for this repo.

## Migration Plan

Install from `build/Camp Sensors.dmg` (`make dmg`) or with `make install`. There is no existing data to move. Removing the app, the CLI, and `~/Library/Application Support/CampSensors` removes everything. Quitting the app leaves the meters' own displays as they were.

## Open Questions

None that change the specs, the approach, or the task breakdown. The byte layout is recorded in the decoder section above. Comparing a decoded reading with the number on a meter LCD is still open.
