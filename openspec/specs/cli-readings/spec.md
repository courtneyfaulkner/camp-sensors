# cli-readings Specification

## Purpose

Lets the user read their meters from the terminal as JSON, in a succinct form for quick checks and scripts and a verbose form for detail and debugging, plus a raw capture stream for decoder work.

## Requirements

### Requirement: Read the selected meters from the terminal
The system SHALL provide a `camp-sensors` command whose `read` subcommand, also run when no subcommand is given, listens for broadcasts until every selected meter has a reading or a timeout passes, prints one JSON object to standard output, and exits. The timeout SHALL default to 15 seconds and SHALL be settable with `--timeout <seconds>`.

#### Scenario: Both selected meters are in range
- **WHEN** the user runs `camp-sensors` and both selected meters are broadcasting
- **THEN** the command prints one JSON object with both meters' readings and exits as soon as both have readings, without waiting for the timeout

#### Scenario: A selected meter is out of range
- **WHEN** the user runs `camp-sensors read --timeout 5` and one selected meter is not broadcasting
- **THEN** after 5 seconds the command prints the JSON object with that meter's reading values as null

### Requirement: Share selections with the menu bar app
The command SHALL use the same selected meters, names, and roles as the menu bar app on this Mac, SHALL allow overriding the settings file path via the `CAMP_SENSORS_SETTINGS` environment variable, SHALL work whether or not the app is running, and SHALL NOT change those settings.

#### Scenario: Custom settings path
- **WHEN** `CAMP_SENSORS_SETTINGS` is set to a non-empty file path
- **THEN** the command loads selections from that file instead of the default settings path

#### Scenario: The app is not running
- **WHEN** the user has selected and named meters in the app, quit it, and runs `camp-sensors`
- **THEN** the output lists those meters with the names the user gave them

#### Scenario: Nothing is selected
- **WHEN** no meter is selected and the user runs `camp-sensors`
- **THEN** the command prints a JSON object with an empty meter list without waiting for the timeout, writes a hint to standard error to select meters in the app or use `--verbose` to see nearby meters, and exits successfully

### Requirement: Succinct output by default
By default the JSON object SHALL contain `schemaVersion`, `bluetooth`, `meters`, and `spreadF`. Each entry in `meters` SHALL contain `label`, `role`, `temperatureF`, `humidityPercent`, `dewPointF`, and `ageSeconds`, listed in selection order. Temperatures and the spread SHALL be in Fahrenheit to one decimal place. A value the command did not hear, or cannot compute, SHALL be `null`.

#### Scenario: Default output
- **WHEN** the user runs `camp-sensors` and the Inside meter reads 15.0 °C at 80 percent humidity
- **THEN** the Inside entry has `label` "Inside", `role` "inside", `temperatureF` 59.0, `humidityPercent` 80, and a `dewPointF` and `ageSeconds`

#### Scenario: The spread cannot be computed
- **WHEN** no selected meter holds the Outside role
- **THEN** `spreadF` is null

### Requirement: Verbose output on request
With `--verbose`, the JSON object SHALL add `scannedAt`, `scanSeconds`, `settingsPath`, and an `others` list of heard meters that are not selected. Every meter entry, selected or not, SHALL add `id`, `shortId`, `name`, `selected`, `temperatureC`, `batteryPercent`, `dewPointC`, `rssi`, `heardAt`, and `raw`, where `raw` holds the latest manufacturer data and service data as hex strings. The verbose form SHALL contain every field of the succinct form with the same meaning.

#### Scenario: Verbose output
- **WHEN** the user runs `camp-sensors --verbose` with one selected meter and one unselected meter in range
- **THEN** `meters` has the selected meter and `others` has the unselected one, each with all verbose fields

#### Scenario: Nearby meters with nothing selected
- **WHEN** no meter is selected and the user runs `camp-sensors --verbose`
- **THEN** the command listens until the timeout and lists every meter it heard in `others`

### Requirement: Format JSON for people and for pipes
The command SHALL pretty-print JSON when standard output is a terminal and print it on a single line otherwise, and SHALL accept `--compact` to force a single line. Keys SHALL be camelCase, dates SHALL be ISO 8601 in UTC, and key order SHALL be stable between runs.

#### Scenario: Piped to another program
- **WHEN** the user runs `camp-sensors | jq .meters`
- **THEN** the command writes a single line of JSON that `jq` parses

### Requirement: Keep the output schema stable
The output SHALL carry `schemaVersion` 1. Renaming or removing a field, or changing its meaning or unit, SHALL increase `schemaVersion`. Adding a field SHALL NOT.

#### Scenario: A script reads the version
- **WHEN** a script reads `schemaVersion` from any output of `read`
- **THEN** it is 1 for this change

### Requirement: Report problems through exit codes
The command SHALL exit with 0 when every selected meter has a reading, 1 when at least one selected meter was not heard before the timeout, 2 when Bluetooth is unavailable, and 64 for invalid arguments. For codes 1 and 2 it SHALL still print the JSON object, with `bluetooth` naming the state (`ready`, `unauthorized`, `poweredOff`, or `unsupported`), and SHALL write a one-line explanation to standard error.

#### Scenario: Bluetooth is off
- **WHEN** Bluetooth is off and the user runs `camp-sensors`
- **THEN** the output has `bluetooth` "poweredOff" and null readings, standard error explains that Bluetooth is off, and the exit code is 2

#### Scenario: Permission is denied
- **WHEN** the terminal app has been denied Bluetooth permission and the user runs `camp-sensors`
- **THEN** the output has `bluetooth` "unauthorized", standard error says to allow Bluetooth for the terminal app in System Settings, and the exit code is 2

#### Scenario: A bad argument
- **WHEN** the user runs `camp-sensors read --timeout banana`
- **THEN** the command prints usage help to standard error and exits with 64

### Requirement: Stream raw advertisements for capture
The system SHALL provide a `capture` subcommand that prints one JSON object per line for every advertisement owned by a registered broadcast handler, with the time, a session peripheral identifier, RSSI, the raw payloads as hex, and the decoded values or null when they do not decode. It SHALL run until interrupted, or for `--duration <seconds>` when given.

#### Scenario: Capturing one meter
- **WHEN** the user runs `camp-sensors capture --duration 30` with one meter in range
- **THEN** the command prints one JSON line per advertisement from that meter for 30 seconds and exits with 0

### Requirement: Never connect from the terminal
The command SHALL obtain readings only from broadcasts and SHALL NOT connect to any meter.

#### Scenario: The command runs while the app is running
- **WHEN** the menu bar app is running and the user runs `camp-sensors`
- **THEN** both receive readings and neither connects to a meter
