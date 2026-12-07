# Tasks

## 1. Project scaffold

- [x] 1.1 Confirm the toolchain. `swift --version` must report Swift 6, which is enough to build the app and the CLI. Running tests needs Xcode 16 or later. If `xcode-select -p` is not inside `Xcode.app`, the Makefile exports `DEVELOPER_DIR` to `/Applications/Xcode.app/Contents/Developer` when that directory exists, and `make test` must pass there. Do not add another test runner, and do not add XcodeGen or an Xcode project.
- [x] 1.2 Create one Swift package (macOS 14, Swift 6 language mode, warnings as errors) with a `CampSensorsCore` library that imports Foundation only and one placeholder Swift Testing test. Add a checked-in `.swift-format` configuration, a `.gitignore` that ignores `.build` and `build/`, and a `Makefile` with `test`, `lint`, `app`, `cli`, and `install` targets. Verify `swift test` passes and `swift format lint --strict --recursive Sources Tests` reports nothing.
- [x] 1.3 Add `CampSensorsBluetooth`, the only target that imports CoreBluetooth. Its scanner yields an `AsyncStream` of availability changes and `Advertisement` values, scans with no service filter and duplicates allowed, starts on `.poweredOn`, and never calls `connect`. Verify `rg -n 'connect\(' Sources` finds no call that connects a peripheral.
- [x] 1.4 Add the `camp-sensors` executable with swift-argument-parser, an embedded Info.plist, and a `capture` subcommand that prints one JSON line per SwitchBot advertisement until Ctrl-C or `--duration`. Decoded fields are null until the decoder exists. Verify `swift build --product camp-sensors` succeeds and `camp-sensors capture --help` exits 0.
- [x] 1.5 Add the SwiftUI app executable and `scripts/build-app.sh`, which wraps the release executable into `Camp Sensors.app` with `LSUIElement` and the Bluetooth usage description, then ad-hoc signs it. The app shows a `MenuBarExtra` (`.window` style) with a thermometer symbol and a panel holding only a Quit button. Verify `make app` succeeds, the launched app has a menu bar item and no Dock icon, and Quit removes the item.

## 2. Reading model

- [x] 2.1 Add `MeterID` (6-byte MAC, string form `AA:BB:CC:DD:EE:FF`, short form its last two bytes), `PlaceRole` (`.inside`, `.outside`), and `Reading` (Celsius `Measurement`, humidity percent, battery percent, RSSI, `heardAt`, raw payloads) with `isStale(at:)` at a 30-second named threshold. Make `MeterID` and `PlaceRole` `CodingKeyRepresentable` so dictionaries keyed by them encode as JSON objects. Verify tests cover the short form, staleness at 29 s (fresh) and 30 s (stale), and a JSON round trip.
- [x] 2.2 Add `DewPoint.celsius(temperature:relativeHumidity:)` using Magnus with a = 17.62 and b = 243.12 °C, returning `nil` at 0 % humidity, and a spread function that returns Inside minus Outside in Fahrenheit degrees. Verify tests pin 20.0 °C at 50 % to 9.26 °C, return `nil` at 0 %, and give +18 °F for 15.0 °C minus 5.0 °C and −9 °F for 5.0 °C minus 10.0 °C.

## 3. Capture and decoder

- [ ] 3.1 With one meter in range, run `camp-sensors capture --duration 60` and confirm one peripheral shows both manufacturer data `0x0969` and service data `0xFD3D` repeatedly. Confirm the manufacturer data begins with the MAC shown in the SwitchBot app. Record the confirmed byte layout and the identity decision (MAC, or the peripheral-UUID fallback) in design.md.
- [ ] 3.2 Save one capture from each meter as a JSON fixture in the format in design.md, with the meter's displayed temperature, humidity, and battery recorded at capture time. Verify both fixtures exist and each display note matches what that meter showed.
- [x] 3.3 Implement `OutdoorMeterDecoder` as pure functions for manufacturer data (MAC, temperature, humidity) and service data (battery), following the confirmed layout. `capture` fills its decoded fields from it. Add a synthetic below-freezing fixture derived from that layout. Verify tests reproduce both captured fixtures and the negative-temperature fixture, and return `nil` for the wrong company id, the wrong device type, a truncated payload, humidity above 100, and battery above 100.

## 4. Reading assembly

- [x] 4.1 Implement `ReadingAssembler` as described in design.md, keeping the latest raw payloads for verbose output. Verify tests cover: no reading until temperature, humidity, and battery have all arrived; battery arriving after temperature; a temperature update that keeps the previous battery and moves `heardAt`; a battery-only update that leaves `heardAt` alone; service data arriving before its peripheral's manufacturer data; two meters kept distinct; a malformed packet leaving the reading unchanged; and an unrelated device creating nothing.
- [x] 4.2 Feed the scanner stream into the assembler on the app's main actor, and restart the scan when the Mac wakes. Verify with both meters advertising that the app logs two distinct `MeterID`s with readings and that `rg -n 'connect\(' Sources` is still empty.

## 5. Selected meters

- [x] 5.1 Add `MeterSettings`, the `SelectionStore` protocol, an in-memory store, and `FileSelectionStore` at `~/Library/Application Support/CampSensors/settings.json` with atomic writes. A missing file loads as empty settings. An unreadable file loads as empty settings; the app moves it aside to `settings.corrupt.json` before the next save, and the CLI does not. Verify tests round-trip settings through the memory and file stores, and that corrupt data loads as empty settings without being overwritten by a read.
- [x] 5.2 Add `MeterRegistry` with `select`, `deselect`, `rename`, and `assign(role:to:)`, each saving immediately, and the derived other list. Verify tests cover: selection order kept across a reload; a heard meter never auto-selected; deselecting an out-of-range meter; name trimming and whitespace clearing; names and roles kept after deselect and reselect and after a reload; a role moving from meter A to meter B; three heard meters with two selected putting only the third on the other list; the other list ordered by RSSI and dropping a meter after 5 minutes of silence; and a reload before any broadcast keeping the selected meters with no readings and an empty other list.

## 6. Menu bar glance

- [x] 6.1 Implement the shared label rule and `GlanceViewModel` as a pure function from registry state and `now` to display structs, using the formatting rules in design.md. Verify tests cover: the thermometer-only status item when nothing has a reading; labels from name, then role, then `Meter EE:FF` marked unnamed; whole-degree status item temperatures in selection order; the placeholder for a selected meter with no reading; the stale mark at 30 s but not 29 s; panel detail including the dew point placeholder at 0 % humidity; the spread present, signed, omitted when a role is missing or has no reading, and marked stale when either side is stale; an unselected meter absent from the status item and present in the other list; the accessibility description; and a message with no temperatures for `.unauthorized`, `.poweredOff`, and `.unsupported`.
- [x] 6.2 Build the SwiftUI status item label and panel over the view model: selected meters with detail and name and role editing, the spread, the other list with select buttons, the availability message, and Quit. Drive `now` with a 1-second main-actor timer. Verify `make app` builds with no warnings.

## 7. CLI readings

- [x] 7.1 Add `ReadingReport` and `ReadSession` in `CampSensorsCore`. Verify tests cover: succinct JSON with `schemaVersion` 1, labels, roles, one-decimal Fahrenheit, nulls for unheard values, and a null `spreadF` when a role is missing; verbose JSON adding identity, battery, Celsius, RSSI, raw hex, `heardAt`, `others`, and scan timing while keeping every succinct field; stable sorted keys; stopping early once every selected meter has a reading; stopping immediately when nothing is selected, but listening for the full timeout with `--verbose`; exit 0, exit 1 when a selected meter is missing, and exit 2 for `.unauthorized`, `.poweredOff`, and `.unsupported`.
- [x] 7.2 Implement `camp-sensors read` as the default subcommand over `ReadSession` and the shared settings file. It pretty-prints to a terminal, prints one line when piped, and honors `--compact` and `--timeout`. It writes one-line explanations to standard error and does not save settings. Invalid arguments exit 64. Verify `camp-sensors --help` and `camp-sensors read --timeout banana` behave that way, and that a settings file written by the app is what the command loads.

## 8. Camp check

- [ ] 8.1 With the laptop awake and both meters in range, select them in the app, give them the Inside and Outside roles, and compare the glance to the meter displays. Verify the status item matches both temperatures to the nearest degree, the panel shows humidity, battery, dew point, time since heard, and the spread, and relaunching keeps the selection, names, and roles.
- [ ] 8.2 Run `camp-sensors` and `camp-sensors --verbose` with the app running, then quit the app and run `camp-sensors` again. Verify the succinct JSON matches both displays, the spread, and the app's labels, the verbose JSON adds identity and raw payloads for the selected meters and lists any other meter heard, the command exits 0, and quitting the app does not change the output.
- [ ] 8.3 Move one meter out of range. Verify the app keeps the last readings and marks that meter stale within about 30 seconds, and `camp-sensors --timeout 5` exits 1 with that meter's values null. Sleep and wake the Mac, and verify the scan resumes without a relaunch and the stale mark clears when a new reading arrives.
- [ ] 8.4 Turn Bluetooth off and back on. Verify the panel explains that Bluetooth is off and shows no temperatures, `camp-sensors` exits 2 with `bluetooth` of `poweredOff` and an explanation on standard error, and both the app and the CLI show readings again after Bluetooth is turned on.
- [x] 8.5 Verify `make lint` passes for the whole repo.

## Workflow follow-up

- Archive the change after the camp check is done and the specs still match the app and the CLI.
