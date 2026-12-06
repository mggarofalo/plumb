# Spec Delta

## Purpose

Gives every scanned room a useful name with as little typing as possible, so rooms can be found and grouped by name.

## ADDED Requirements

### Requirement: Suggested room name
When the user keeps the first scan of a new room, the app SHALL suggest a name taken from the scanner's room-type label, otherwise from the detected objects, otherwise "Room N".

#### Scenario: Scanner labels the room
- **WHEN** the scanner labels the room as a bedroom
- **THEN** the suggested name is "Bedroom"

#### Scenario: Named from objects
- **WHEN** the scanner gives no room-type label and a toilet or bathtub is detected
- **THEN** the suggested name is "Bathroom"

#### Scenario: Object rules
- **WHEN** there is no room-type label and the detected objects include a bed, or a stove, oven or refrigerator
- **THEN** the suggestion is "Bedroom" for a bed and "Kitchen" for a stove, oven or refrigerator, with bathroom fixtures taking precedence, then bed, then kitchen appliances

#### Scenario: Nothing to go on
- **WHEN** there is no room-type label, none of those objects is detected, and the home has 3 rooms
- **THEN** the suggested name is "Room 4"

### Requirement: Duplicate names are numbered
The app SHALL add the next free number to a suggested name that already exists in the same home.

#### Scenario: Second bedroom
- **WHEN** "Bedroom" already exists in the home and the suggestion would be "Bedroom"
- **THEN** the suggestion is "Bedroom 2"

### Requirement: Accept or rename
The app SHALL let the user accept the suggested name in one tap or type another, and SHALL let the user rename a room at any time.

#### Scenario: Renaming
- **WHEN** the user renames "Bedroom 2" to "Nursery"
- **THEN** every screen that shows the room shows "Nursery"

### Requirement: Rooms always have a name
The app SHALL never leave a room without a name.

#### Scenario: Clearing the name
- **WHEN** the user clears a room's name field and confirms
- **THEN** the room keeps its previous name
