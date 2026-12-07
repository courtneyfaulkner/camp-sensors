# menu-bar-glance Specification

## Purpose

Shows the user's selected meters in the Mac menu bar, including freshness, dew point, and the Inside-minus-Outside temperature spread, and lets the user manage meters from a panel opened from the status item.

## Requirements

### Requirement: Keep a status item in the menu bar
The system SHALL show exactly one status item in the menu bar while the app is running, SHALL keep it visible and clickable even when it has no temperatures to show, and SHALL NOT show a Dock icon.

#### Scenario: Nothing to show yet
- **WHEN** no selected meter has a reading
- **THEN** the status item shows a thermometer symbol and no temperatures, and clicking it opens the panel

#### Scenario: The app is running
- **WHEN** the app is running
- **THEN** it has a menu bar status item and no Dock icon

### Requirement: Quit from the panel
The system SHALL offer a Quit control in the panel. Quitting SHALL remove the status item and stop listening for broadcasts.

#### Scenario: The user quits the app
- **WHEN** the user chooses Quit in the panel
- **THEN** the status item is removed and the app stops listening for broadcasts

### Requirement: Label each selected meter
The system SHALL label each selected meter with its name if it has one, otherwise with its role ("Inside" or "Outside") if it has one, otherwise with "Meter" followed by its short identity, and SHALL show the last form distinguished as unnamed.

#### Scenario: A named meter
- **WHEN** a selected meter is named "Hammock"
- **THEN** the glance labels it "Hammock"

#### Scenario: A meter with only a role
- **WHEN** a selected meter has no name and holds the Outside role
- **THEN** the glance labels it "Outside"

#### Scenario: A meter with neither
- **WHEN** a selected meter has no name and no role
- **THEN** the glance labels it "Meter" with its short identity, marks it as unnamed, and the user can name it from the panel

### Requirement: Glance temperatures from the menu bar
The system SHALL show each selected meter's label and temperature in whole degrees Fahrenheit in the status item, in selection order, SHALL mark stale temperatures there, and SHALL omit meters that are not selected.

#### Scenario: Selected meters have readings
- **WHEN** two selected meters each have a reading
- **THEN** the status item shows both labels and both temperatures in whole degrees Fahrenheit, in selection order

#### Scenario: A selected meter has no reading yet
- **WHEN** a selected meter has not produced a reading since launch
- **THEN** the status item shows its label with a placeholder instead of a temperature

#### Scenario: A selected meter is stale
- **WHEN** a selected meter's reading is stale
- **THEN** the status item shows its last temperature with a visible stale mark

#### Scenario: An unselected meter is heard
- **WHEN** a meter the user has not selected broadcasts a reading
- **THEN** the status item does not show that meter

### Requirement: Show detail in the panel
The system SHALL show, in the panel, each selected meter's temperature to one decimal place in Fahrenheit, relative humidity in whole percent, battery level in percent, dew point in whole degrees Fahrenheit, and how long ago the reading was heard.

#### Scenario: The user opens the panel
- **WHEN** the user opens the panel and a selected meter has a reading
- **THEN** the panel shows that meter's temperature, humidity, battery level, dew point, and time since heard

#### Scenario: Dew point is undefined
- **WHEN** a selected meter reports 0 percent relative humidity
- **THEN** the panel shows a placeholder instead of a dew point

### Requirement: Show the Inside-minus-Outside spread
The system SHALL show the Inside meter's temperature minus the Outside meter's temperature, as a signed difference in whole Fahrenheit degrees, when the meters holding the Inside and Outside roles are both selected and both have readings. The spread SHALL be marked stale when either reading is stale.

#### Scenario: Both roles have readings
- **WHEN** the Inside meter reads 15.0 °C and the Outside meter reads 5.0 °C
- **THEN** the panel shows a spread of +18 °F

#### Scenario: Outside is warmer
- **WHEN** the Inside meter reads 5.0 °C and the Outside meter reads 10.0 °C
- **THEN** the panel shows a spread of −9 °F

#### Scenario: A role is unassigned or has no reading
- **WHEN** no selected meter holds the Inside role, no selected meter holds the Outside role, or either one has no reading
- **THEN** the panel omits the spread

### Requirement: Mark a quiet selected meter stale
The system SHALL treat a reading as stale once at least 30 seconds have passed since it was heard, SHALL show the stale mark within 5 seconds of that moment even if no other broadcast arrives, and SHALL keep showing the last readings while stale.

#### Scenario: Just under the threshold
- **WHEN** a selected meter was last heard 29 seconds ago
- **THEN** the glance does not mark it stale

#### Scenario: The meter goes quiet
- **WHEN** a selected meter has not been heard for 30 seconds and nothing else is broadcasting
- **THEN** within 5 seconds the glance marks it stale and still shows its last readings

#### Scenario: The meter is heard again
- **WHEN** a stale selected meter broadcasts new temperature and humidity
- **THEN** the glance shows the new readings and clears the stale mark

#### Scenario: The Mac wakes from sleep
- **WHEN** the Mac wakes and a selected meter was last heard before sleep
- **THEN** the glance shows that meter's last readings marked stale, listening resumes without user action, and the stale mark clears when a new reading arrives

### Requirement: Manage meters from the panel
The system SHALL list, in the panel under Nearby, heard meters that are not selected, each with its short identity and latest temperature, ordered strongest signal first, and SHALL let the user select or deselect meters and edit a selected meter's name and role there.

#### Scenario: Nothing is selected yet
- **WHEN** the user has not selected any meter and at least one meter is heard
- **THEN** the status item shows no temperatures and the panel lists the heard meters the user can select

#### Scenario: The user selects from the other list
- **WHEN** the user selects a meter from that list
- **THEN** the meter leaves the list and its label and temperature appear in the status item

#### Scenario: The user deselects a meter
- **WHEN** the user deselects one of their meters and that meter is still heard
- **THEN** the meter leaves the status item and appears in the other list

#### Scenario: The nearest meter is first
- **WHEN** two unselected meters are heard and one has a stronger signal
- **THEN** the stronger one is listed first

### Requirement: Explain when Bluetooth is unavailable
The system SHALL show, in place of readings, a sentence explaining why readings are unavailable and what the user can do, when Bluetooth is starting, when Bluetooth permission is denied or restricted, when Bluetooth is turned off, or when the Mac does not support Bluetooth Low Energy. It SHALL NOT show temperatures in these states, and SHALL resume listening without a relaunch when Bluetooth becomes available.

#### Scenario: Bluetooth is starting
- **WHEN** the app has started scanning and Bluetooth has not yet reported ready
- **THEN** the panel shows a waiting message and the status item shows no temperatures

#### Scenario: Permission is denied
- **WHEN** Bluetooth permission is denied
- **THEN** the panel explains that readings need Bluetooth permission and how to grant it in System Settings, and the status item shows no temperatures

#### Scenario: Bluetooth is off
- **WHEN** Bluetooth is turned off
- **THEN** the panel explains that Bluetooth is off and the status item shows no temperatures

#### Scenario: Bluetooth is turned back on
- **WHEN** Bluetooth is turned on while the app is running
- **THEN** the app resumes listening and shows readings as they arrive

### Requirement: Describe the status item to assistive technology
The system SHALL give the status item an accessibility description that states each selected meter's label, temperature, and whether it is stale, in words.

#### Scenario: VoiceOver reads the status item
- **WHEN** VoiceOver focuses the status item and the Inside meter reads 54 °F and is stale
- **THEN** it hears the label Inside, 54 degrees Fahrenheit, and that the reading is stale
