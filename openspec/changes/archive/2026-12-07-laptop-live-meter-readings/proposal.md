# Proposal

## Why

A laptop open beside a tent or a vehicle can hear the SwitchBot Outdoor Meters that are already broadcasting the sleeping space and the air outside. The SwitchBot app is a phone app with an account. This change puts those broadcasts on the Mac menu bar, with no hub, no account, and no paired connection.

## What Changes

- A Mac app, used while the laptop is awake and open, hears Outdoor Meter broadcasts and shows the latest readings from the user's meters.
- The v1 glance is the menu bar: a status item with temperatures, and a panel opened from it with detail and meter management. A window, Notification Center widget, and desktop widget are later surfaces over the same readings, not part of this change.
- The app hears every Outdoor Meter in range, including meters that belong to someone else.
- The user selects which meters are theirs. That set is remembered on this Mac. The glance shows only those meters. A meter is never selected just because it was heard.
- Other heard meters stay in a separate list, with enough identity and temperature to tell them apart, so one can be claimed later.
- Each selected meter can be given a free-text name and, separately, one of two roles: Inside or Outside. Inside is the sleeping space, a tent or a vehicle or a cabin. Outside is the air around it. Roles drive the spread; names are only labels.
- The glance shows temperature, humidity, battery, dew point, and how long ago each reading was heard. It also shows the Inside-minus-Outside temperature spread, so condensation risk is visible without opening a chart.
- Readings come only from broadcast advertisements, including scan responses. Neither the app nor the CLI connects to a meter or downloads the onboard history log.
- A `camp-sensors` command prints the same selected meters as JSON. The default is a short object for a glance or a script. `--verbose` adds identity, battery, raw payloads, and nearby meters that are not selected. `capture` streams raw advertisements, one JSON object per line, for decoder work.
- The CLI reads the meters the user selected in the app. It does not select, name, or assign roles.
- Other phones and other camping hardware are out of scope. Another meter is in scope as a handler appended to `BroadcastRouter.handlers`. This change ships the W3400010 handler only.

Assumptions recorded for review:

- The menu bar is the right first surface for an evening with the laptop open.
- Fahrenheit is the display unit.
- Mine versus other is the only grouping. There are no per-friend folders or shared accounts. The usual setup is one meter inside the sleeping space and one outside. The glance shows however many meters are selected.
- Naming is manual because the meters are identical on the air. Selection, naming, and role are independent: a selected meter can be unnamed and have no role.
- A reading is stale after 30 seconds of silence. The meters advertise about every 4 seconds, so that gap means the laptop cannot hear the meter, not that the meter has failed.
- The app and the CLI share one settings file. The app is not sandboxed, so a rebuilt copy keeps its selections without a paid developer account.
- Building the app and CLI needs the Swift 6 Command Line Tools. Running the tests needs Xcode 16 or later, because the Command Line Tools do not include a test framework.

## Capabilities

### New Capabilities

- `outdoor-meter-broadcast`: Hear SwitchBot Outdoor Meter advertisements without connecting, identify each meter stably, and keep the latest temperature, humidity, battery, signal strength, and time heard for every meter in range.
- `selected-meters`: Remember which meters the user has claimed, with each meter's name and role, and keep every other heard meter out of the main readings.
- `menu-bar-glance`: Show the selected meters in the Mac menu bar with freshness, dew point, and the Inside-minus-Outside spread, and let the user manage meters from the panel.
- `cli-readings`: Print the selected meters as JSON from the terminal, succinct by default and verbose on request, and stream raw advertisements for capture.

### Modified Capabilities

- None. The project has no existing specs.

## Impact

- Greenfield Mac app and CLI. Both are Swift Package Manager targets in one package.
- Uses the Mac's Bluetooth radio through the standard Bluetooth permission. The app scans only while it is running and the Mac is awake. The CLI scans only for the length of the command.
- The app and the CLI share `~/Library/Application Support/CampSensors/settings.json`.
- Depends on the SwitchBot Indoor/Outdoor Thermo-Hygrometer (model W3400010) advertisement layout: company id `0x0969`, service data UUID `0xFD3D`, device type `0x77`. The layout is the published WoSensorTHO map, checked against captured broadcasts.
- No cloud, hub, SwitchBot account, or Bluetooth connection. One dependency: swift-argument-parser, for the CLI.
