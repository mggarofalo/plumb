# Spec Delta

## Purpose

Keeps every scan safely on the device, works with no network or account, and removes data only when the user has confirmed exactly what will go.

## ADDED Requirements

### Requirement: Complete scan bundles
The app SHALL store each kept scan on the device as one bundle holding the raw scan data, the scanner's room result, the app's own room geometry, a 3D model and a thumbnail, and SHALL show a scan only once its whole bundle is written.

#### Scenario: Scan saved
- **WHEN** the user keeps a scan
- **THEN** all five parts of its bundle exist on the device and the scan appears in its room

#### Scenario: Write failure
- **WHEN** writing any part of a scan's bundle fails
- **THEN** no partial scan appears in the library, and the app tells the user the scan could not be saved

#### Scenario: Scanner result contains an undefined number
- **WHEN** the scanner's room result contains a number that is not finite (NaN or infinity)
- **THEN** the bundle is written, the value is stored as an explicit not-a-number or infinity marker rather than 0 or a dropped field, and reading the bundle back yields the same non-finite value

### Requirement: Offline and account-free
The app SHALL provide every MVP feature with no network connection, account or purchase, and SHALL NOT send scan data off the device except when the user shares a 3D model through the share sheet.

#### Scenario: Airplane mode
- **WHEN** the device is in airplane mode
- **THEN** scanning, review, measurements, naming, grouping, tagging and deletion all work

### Requirement: Confirmed deletion
The app SHALL delete a scan, a room or a home only after a confirmation that names what will be removed and how many scans it contains, and SHALL remove the records and files together.

#### Scenario: Deleting a room
- **WHEN** the user deletes the room "Kitchen", which has 2 scans
- **THEN** the confirmation reads "Delete Kitchen and its 2 scans?", and after confirming, the room, both scans and their files are gone

#### Scenario: Cancelling a delete
- **WHEN** the user cancels the confirmation
- **THEN** nothing is removed

### Requirement: Orphaned files are cleaned up
At launch the app SHALL delete any scan files that no scan refers to, except raw data still waiting for recovery.

#### Scenario: Orphan bundle at launch
- **WHEN** a scan bundle exists with no scan referring to it and no interrupted processing is pending for it
- **THEN** the bundle is deleted at launch

#### Scenario: Pending recovery is kept
- **WHEN** raw data from an interrupted scan exists at launch
- **THEN** it is not deleted, and the app offers to finish processing it

### Requirement: Scan provenance
The app SHALL record the device model, OS version and capture duration with each scan, and SHALL show them in the scan's details.

#### Scenario: Viewing scan details
- **WHEN** the user opens the details of a scan made on an iPhone 16 Pro running iOS 26.2
- **THEN** the details show "iPhone 16 Pro · iOS 26.2" and the capture duration
