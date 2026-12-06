# Spec Delta

## Purpose

Groups scans into rooms and rooms into homes, so a whole house can be scanned room by room and browsed as a list.

## ADDED Requirements

### Requirement: Home, room and scan hierarchy
The app SHALL organise data as Home → Room → Scans and SHALL create a home named "My Home" on first launch.

#### Scenario: First launch
- **WHEN** the app opens for the first time on a device that can scan
- **THEN** "My Home" exists, it has no rooms, and Scan is one tap away

### Requirement: Managing homes
The app SHALL let the user create, rename and delete homes, and SHALL always keep at least one home.

#### Scenario: Creating a second home
- **WHEN** the user creates a home named "Cabin"
- **THEN** the library lists "My Home" and "Cabin"

#### Scenario: Deleting the last home
- **WHEN** the user deletes the only home
- **THEN** after confirmation its rooms and scans are removed and an empty "My Home" is created

### Requirement: Moving scans and rooms
The app SHALL let the user move a scan to another room and a room to another home, keeping the moved item's data and measurements.

#### Scenario: Moving a scan
- **WHEN** the user moves a scan from "Bedroom" to "Bedroom 2"
- **THEN** the scan is listed under "Bedroom 2" and shows the same measurements as before

#### Scenario: Moving a room
- **WHEN** the user moves "Garage" from "My Home" to "Cabin"
- **THEN** "Garage" and all its scans are listed under "Cabin"

### Requirement: Primary scan per room
A room SHALL be able to hold several scans, exactly one of which is primary, and the room SHALL show the primary scan's measurements.

#### Scenario: Second scan of a room
- **WHEN** the user keeps a second scan of a room
- **THEN** the app asks whether it becomes the primary scan, and the room's measurements follow the answer

#### Scenario: Deleting the primary scan
- **WHEN** the user deletes a room's primary scan and another scan remains
- **THEN** the most recent remaining scan becomes primary

#### Scenario: Room with no scans
- **WHEN** a room's last scan is moved or deleted
- **THEN** the room remains, shows "No scan yet", and offers Scan

### Requirement: Floor labels
The app SHALL let the user set or clear a free-text floor label on a room, and SHALL group a home's room list under floor headers when any room has a label.

#### Scenario: Grouping by floor
- **WHEN** two rooms are labelled "Upstairs" and one has no label
- **THEN** the home shows the two rooms under an "Upstairs" header and the third under "No floor"

#### Scenario: No labels
- **WHEN** no room in a home has a floor label
- **THEN** the room list has no floor headers
