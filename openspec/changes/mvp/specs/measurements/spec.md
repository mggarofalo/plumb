# Spec Delta

## Purpose

Produces a full set of room, wall, opening and object measurements for every successful scan, computed from that room's own scan and never missing.

## ADDED Requirements

### Requirement: Room and wall measurements
For every kept scan the app SHALL produce the room's floor area, perimeter, bounding length × width and ceiling height, and every wall's length and height. Ceiling height is the median wall height.

#### Scenario: Rectangular room
- **WHEN** a scan's geometry is a rectangular room with walls of 4.00 m and 3.00 m and a wall height of 2.40 m
- **THEN** the room shows 4 wall lengths and 4 wall heights, floor area 12.0 m², perimeter 14.00 m, length × width 4.00 × 3.00 m and ceiling height 2.40 m, each computed within 1 mm (0.01 m² for area) of the geometry

#### Scenario: L-shaped room
- **WHEN** a scan's floor is an L-shaped polygon of 6 walls enclosing 20.0 m²
- **THEN** floor area is 20.0 m² within 0.01 m², computed from the floor polygon rather than the bounding box

### Requirement: Opening and object measurements
For every door, window and opening the app SHALL produce width and height, plus sill height for windows. For every object it SHALL produce width × depth × height, labelled "bounding box".

#### Scenario: Windows
- **WHEN** a scan has 2 windows, one 1.20 m wide, 1.50 m high, with its bottom edge 0.90 m above the floor
- **THEN** each window shows width, height and sill height, and that window shows 1.20 m, 1.50 m and 0.90 m within 1 mm of the geometry

#### Scenario: Object
- **WHEN** a scan contains a table whose bounding box is 1.60 × 0.90 × 0.75 m
- **THEN** the table shows "1.60 × 0.90 × 0.75 m · bounding box"

### Requirement: Measurements are computed, not stored
The app SHALL compute measurements on demand from the scan's stored room geometry and the user's inputs, SHALL NOT store computed values, and SHALL show the measurement rule version in the scan's details.

#### Scenario: Rule update
- **WHEN** a new app version changes the measurement or tolerance rule and the user reopens an older scan
- **THEN** the scan shows values from the new rule, its details show the new rule version, and no data migration runs

### Requirement: Each room is measured from its own scan
The app SHALL compute a room's measurements only from that room's primary scan.

#### Scenario: Two rooms in a home
- **WHEN** a home has two scanned rooms
- **THEN** neither room's measurements change when the other room is rescanned, moved or deleted

### Requirement: A number is always shown
The app SHALL show a value for every measurement listed in this capability, whatever its grade.

#### Scenario: Low-confidence wall
- **WHEN** a 3.40 m wall is low confidence and has no other penalty
- **THEN** its length is still shown, as "≈ 3.40 m ± 12 cm · Check"

### Requirement: Field accuracy targets
On an iPhone 16 Pro, at least 90% of wall lengths up to 5 m and 90% of door and window widths SHALL be within ±3 cm of a tape measurement (the mean of two readings), and floor area within ±3%. These figures are hypotheses until the accuracy spike confirms or revises them.

#### Scenario: Accuracy spike
- **WHEN** 5 rooms are each scanned 3 times on an iPhone 16 Pro and about 30 walls, 10 openings and 5 ceiling heights are each tape-measured twice
- **THEN** the spread between the two tape readings is reported as the tape reading error, and at least 90% of walls up to 5 m and of opening widths are within ±3 cm, and floor areas within ±3%, or these targets are revised in this spec from the measured results
