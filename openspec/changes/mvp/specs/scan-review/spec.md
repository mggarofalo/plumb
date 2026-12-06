# Spec Delta

## Purpose

Lets the user look over a scanned room: its measurements in an organised list, a top-down plan with dimensions, and the 3D model, which can be shared.

## ADDED Requirements

### Requirement: Measurement list
Opening a room SHALL show its primary scan's measurements in sections for the room, walls, doors and windows, and objects, each measurement with its value, tolerance and grade.

#### Scenario: Opening a scanned room
- **WHEN** the user opens a room whose primary scan has 4 walls, 1 door, 2 windows and 5 objects
- **THEN** the room screen shows a Room section, 4 walls, 3 openings and the object list, each value with its tolerance and grade

#### Scenario: Measurement details
- **WHEN** the user taps a measurement
- **THEN** its details show the value, tolerance, grade, any penalty reasons, any reference check, and an action to enter a tape value

### Requirement: Top-down plan
The room screen SHALL offer a top-down plan of the walls, doors and windows, with each wall labelled with its length in the current unit.

#### Scenario: Plan labels
- **WHEN** the user opens the plan of a room whose 4 walls measure 4.00, 3.00, 4.00 and 3.00 m and the unit is Metres
- **THEN** the plan shows the room outline with its door and windows, and each wall is labelled with its length, matching the measurement list

#### Scenario: Selecting a wall on the plan
- **WHEN** the user taps a wall on the plan
- **THEN** that wall's measurement details open

### Requirement: 3D model and sharing
The room screen SHALL offer the scan's 3D model, which the user can rotate and zoom, and SHALL let the user share the model file through the system share sheet.

#### Scenario: Sharing the model
- **WHEN** the user taps Share on a scan's 3D model
- **THEN** the share sheet opens with the scan's USDZ file, named after the room
