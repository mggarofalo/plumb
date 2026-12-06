# Spec Delta

## Purpose

Captures exactly one room per scanning session with the LiDAR room scanner, without ever losing what the user scanned, and tells the user how good the scan is before they keep it.

## ADDED Requirements

### Requirement: One room per scan session
The app SHALL capture exactly one room per scanning session and SHALL turn a finished session into exactly one scan of that room.

#### Scenario: Finishing a room
- **WHEN** the user starts a scan from a home, walks the room and taps Done
- **THEN** one scan is created containing that one room's walls, openings, floor and objects

### Requirement: Raw scan data is saved before processing
The app SHALL write the raw scan data to the device as soon as the user taps Done and before the room is built from it, so a crash or failed build never loses the capture.

#### Scenario: App killed while the room is being built
- **WHEN** the app is terminated after the user tapped Done but before the room finished building
- **THEN** on next launch the app offers "Finish processing 1 scan", and accepting produces the scan as if processing had not been interrupted

#### Scenario: User declines recovery
- **WHEN** the app offers to finish processing an interrupted scan and the user chooses Discard
- **THEN** the raw data is deleted and no scan is created

### Requirement: Capture-time warnings
While scanning, the app SHALL show a non-blocking warning when the session passes 5 minutes, when the scanner reports too little light, or when the device reports serious thermal pressure, and SHALL record each warning with the scan.

#### Scenario: Long scan
- **WHEN** scan time reaches 5:00
- **THEN** a non-blocking warning appears, scanning continues, and the saved scan records a long-scan warning

#### Scenario: Low light
- **WHEN** the scanner reports that the environment is too dark
- **THEN** a warning asks the user to add light, and the saved scan records a low-light warning

### Requirement: Failed scans are reported, not saved
The app SHALL report a scan as failed, with a reason the user can act on, when the built room contains no walls or the room cannot be built, and SHALL NOT save it as a scan.

#### Scenario: No walls found
- **WHEN** a session finishes and the built room has zero walls
- **THEN** the app shows "No walls found. Scan again in better light." with a Scan Again action, and no scan is added to the library

### Requirement: Quality summary before keeping a scan
Before a scan is added to the library, the app SHALL show a summary of its duration, warnings, the number of surfaces that need checking, and the room closure result, with Keep and Rescan actions.

#### Scenario: Several low-confidence surfaces
- **WHEN** a finished scan has 6 walls of which 3 are low confidence
- **THEN** the summary shows "3 surfaces need checking" with Keep and Rescan

#### Scenario: Rescan from the summary
- **WHEN** the user taps Rescan on the summary
- **THEN** the scan just captured is discarded and a new session starts for the same room
