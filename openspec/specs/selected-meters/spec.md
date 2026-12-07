# selected-meters Specification

## Purpose

Remembers which Outdoor Meters the user has claimed as theirs, with each meter's name and role, and keeps every other heard meter available to claim without putting it in the main readings.

## Requirements

### Requirement: Remember the meters the user selects
The system SHALL remember each meter the user selects as theirs, in the order they were selected, and SHALL restore that set and order on the next launch.

#### Scenario: A selection survives relaunch
- **WHEN** the user selects a heard meter and later opens the app again
- **THEN** that meter is still selected

#### Scenario: Selection order is kept
- **WHEN** the user selects meter A and then meter B and later opens the app again
- **THEN** the selected meters are listed A first, then B

#### Scenario: A newly heard meter stays unselected
- **WHEN** a meter the user has never selected broadcasts a reading
- **THEN** the system does not select it

### Requirement: Select and deselect a meter
The system SHALL let the user select a heard meter that is not theirs, and SHALL let the user deselect a meter that is theirs, whether or not it is currently heard.

#### Scenario: The user claims a meter
- **WHEN** the user selects a heard meter that is not theirs
- **THEN** that meter becomes theirs and is added after any already selected meters

#### Scenario: The user releases a meter
- **WHEN** the user deselects one of their meters
- **THEN** that meter is no longer theirs

#### Scenario: The user releases a meter that is out of range
- **WHEN** the user deselects one of their meters that has not been heard since launch
- **THEN** that meter is no longer theirs and does not appear anywhere until it is heard again

### Requirement: Name a meter
The system SHALL let the user give a selected meter a free-text name, SHALL trim surrounding whitespace, SHALL treat an empty name as no name, and SHALL keep the name across launches and while the meter is deselected.

#### Scenario: The user names a meter
- **WHEN** the user names a selected meter "  Back porch "
- **THEN** the meter's name is "Back porch"

#### Scenario: The user clears a name
- **WHEN** the user replaces a meter's name with only whitespace
- **THEN** the meter has no name

#### Scenario: Names remain after a relaunch
- **WHEN** the user has named selected meters and opens the app again
- **THEN** each selected meter still has the name the user gave it

#### Scenario: Deselecting keeps the name
- **WHEN** the user deselects a named meter and later selects it again
- **THEN** the meter has the name it had before

### Requirement: Assign the Inside and Outside roles
The system SHALL let the user give a selected meter the Inside role, the Outside role, or no role. At most one meter SHALL hold each role. Assigning a role that another meter holds SHALL move the role to the newly chosen meter. Roles SHALL be kept across launches and while the meter is deselected.

#### Scenario: The user assigns a role
- **WHEN** the user gives a selected meter the Inside role
- **THEN** that meter holds the Inside role

#### Scenario: A role moves to another meter
- **WHEN** meter A holds the Inside role and the user gives meter B the Inside role
- **THEN** meter B holds the Inside role and meter A has no role

#### Scenario: Roles remain after a relaunch
- **WHEN** the user has assigned roles and opens the app again
- **THEN** each meter still holds the role it had

#### Scenario: Legacy tent role loads as Inside
- **WHEN** an existing settings file stores a role under the legacy key `"tent"`
- **THEN** the system loads it as the Inside role and writes `"inside"` on the next save

### Requirement: Keep unselected meters out of the main readings
The system SHALL keep a heard meter that is not the user's out of the main readings, SHALL show it in a separate list with its short identity and latest temperature, and SHALL drop it from that list after 5 minutes without a broadcast.

#### Scenario: Another person's meter is nearby
- **WHEN** a meter the user has not selected broadcasts a reading
- **THEN** the main readings omit that meter and the separate list shows it with its short identity and latest temperature

#### Scenario: Only selected meters are main readings
- **WHEN** one heard meter is selected and another heard meter is not
- **THEN** the main readings include only the selected meter

#### Scenario: A passing meter leaves the list
- **WHEN** an unselected meter has not broadcast for 5 minutes
- **THEN** the separate list no longer shows it

### Requirement: Keep a selected meter that is not advertising
The system SHALL keep a selected meter in the user's set when it is not currently advertising, and SHALL NOT invent a reading for it.

#### Scenario: Relaunch before a selected meter advertises
- **WHEN** the app launches and a selected meter has not yet produced a reading
- **THEN** the meter stays selected and has no reading until one arrives

#### Scenario: An absent unselected meter is forgotten
- **WHEN** the app launches and a meter the user never selected is not advertising
- **THEN** that meter does not appear in the separate list

### Requirement: Recover from unreadable saved selections
The system SHALL start with no selected meters, rather than failing to launch, when the saved selections cannot be read. The app SHALL move an unreadable settings file aside to `settings.corrupt.json` rather than overwriting it on save, and the CLI SHALL leave it untouched.

#### Scenario: Saved data is corrupt in the app
- **WHEN** the app launches and the saved selections cannot be decoded
- **THEN** the app moves the unreadable file to `settings.corrupt.json`, runs with no selected meters, and lets the user select meters again

#### Scenario: Saved data is corrupt in the CLI
- **WHEN** the CLI loads saved selections that cannot be decoded
- **THEN** the CLI runs with no selected meters and leaves the unreadable file untouched
