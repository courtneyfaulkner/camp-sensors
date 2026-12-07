# Camp Sensors

A Mac menu bar glance for the temperature where you sleep and the temperature outside, read from SwitchBot Outdoor Meters. The Mac hears the broadcasts. It does not pair with a meter, and it does not use a SwitchBot account, hub, or cloud.

Assign one selected meter the Inside role and one the Outside role. Inside is the sleeping space: a tent, a vehicle, or a cabin. Outside is the air around it. The status item shows both temperatures, and the panel shows the Inside-minus-Outside spread in Fahrenheit, which is the gap that matters for condensation. A `camp-sensors` command prints the same selected meters as JSON.

## Hardware

This decodes one device: the **SwitchBot Indoor/Outdoor Thermo-Hygrometer, model W3400010** (also sold as the Outdoor Meter, and called WoSensorTHO in SwitchBot's BLE notes).

On the air it looks like this:

- Bluetooth company id `0x0969`
- Service data UUID `FD3D`
- Device type byte `0x77` (`w`) or `0x57` (`W`)

Temperature and humidity are in the manufacturer data. Battery is in the service data, which often arrives in the scan response rather than the primary advertisement. The meter's identity is the MAC address in the manufacturer data. The short label is the last two bytes (`58:58`), which you can match against the MAC in the SwitchBot app.

The indoor SwitchBot Meter (WoSensorTH, type `T` / `t`), Meter Plus, and Meter Pro use other device types and other byte layouts. Those advertisements are ignored, as is every other Bluetooth device.

`BroadcastRouter.handlers` is the list of parsers, tried in order. The W3400010 entry matches company id `0x0969` or service UUID `FD3D`, then `OutdoorMeterDecoder` reads the bytes. Another meter is another value in that list: a `matches` check and a `decode` function that returns an empty result for packets it does not own. The first handler that returns a reading wins. There is no plugin loader. `capture` prints every advertisement a handler matches, so the bytes are available before the decoder is done.

## What you see

The status item is `Inside 54° · Outside 41°`. A stale temperature, 30 seconds since the last climate broadcast, gets a `?`. With nothing selected, the item is a thermometer.

The panel shows humidity, battery, dew point, and how long ago the reading was heard. Each selected meter has a name and an Inside / Outside / No role row. Roles are separate from names. A saved role named `tent` still loads, and is stored as `inside` the next time settings are saved. Hearing a meter does not select it. Other meters heard in the last five minutes are listed under Nearby.

Temperatures on screen are Fahrenheit. The broadcast is Celsius at 0.1° resolution. The CLI reports both.

## Install

Requires macOS 14 or later, with Bluetooth on.

**Disk image.** From a checkout:

```sh
make dmg
```

That writes `build/Camp Sensors.dmg`. Open it, drag **Camp Sensors** to Applications, and copy `camp-sensors` to a directory on your `PATH`, for example `~/.local/bin`.

The app is ad-hoc signed unless `CODESIGN_IDENTITY` is set to a Developer ID. Gatekeeper will block the first open of an ad-hoc build. Right-click the app and choose Open, or clear the quarantine flag:

```sh
xattr -dr com.apple.quarantine "/Applications/Camp Sensors.app"
```

**From source.**

```sh
make install
```

That builds the app into `~/Applications` and the CLI into `~/.local/bin` (`PREFIX` overrides the CLI directory).

The first launch asks for Bluetooth permission. The CLI's permission belongs to the terminal app that runs it (Terminal, iTerm, or similar), not to the `camp-sensors` binary.

## CLI

```sh
camp-sensors
camp-sensors --verbose
camp-sensors capture --duration 30
```

Stdout is JSON, schema version 1. Pretty-printed in a terminal, one line when piped. `--compact` forces one line. `--timeout` bounds the wait, in seconds, and defaults to 15. The command returns as soon as every selected meter has a complete reading.

| Exit | Meaning |
| --- | --- |
| 0 | Every selected meter was heard. Also used when nothing is selected. |
| 1 | A selected meter was not heard before the timeout. |
| 2 | Bluetooth is off, not permitted, or unsupported. |
| 64 | Bad arguments. |

Explanations for exits 1 and 2 go to stderr, so stdout stays JSON. `capture` prints one JSON object per SwitchBot advertisement until Ctrl-C or `--duration`.

The app and the CLI share `~/Library/Application Support/CampSensors/settings.json`. Only the app writes it. The CLI does not select, name, or assign roles.

## Build and test

Swift 6. Tests need Xcode 16 or later, because the Command Line Tools do not include Swift Testing. If `xcode-select` points at the Command Line Tools, the Makefile uses `/Applications/Xcode.app` when that install exists.

```sh
make test
make lint
make app
make cli
make dmg
```

`make test` and `make lint` are the checks that do not need a meter nearby.
