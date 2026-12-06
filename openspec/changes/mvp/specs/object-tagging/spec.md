# Spec Delta

## Purpose

Labels the furniture and fixtures found in each scan automatically, shows how sure the scanner was, and lets the user correct any label.

## ADDED Requirements

### Requirement: Automatic tags
The app SHALL tag every object the scanner detects with a readable label built from the scanner's object category and, where reported, its shape or style attributes.

#### Scenario: Attributed object
- **WHEN** the scanner detects a sofa with an L-shaped attribute
- **THEN** its tag reads "L-shaped sofa"

#### Scenario: Plain object
- **WHEN** the scanner detects a refrigerator with no attributes
- **THEN** its tag reads "Refrigerator"

### Requirement: Tag confidence
The app SHALL show the scanner's confidence for each tag and SHALL mark low-confidence tags.

#### Scenario: Low-confidence object
- **WHEN** the scanner reports low confidence for an object
- **THEN** its tag is shown with a "?" mark and its details say "Low confidence"

### Requirement: Correcting tags
The app SHALL let the user change an object's tag to another category or remove it, and SHALL keep the scanner's original tag alongside the correction.

#### Scenario: Changing a tag
- **WHEN** the user changes a "Table" tag to "Storage"
- **THEN** the room shows the object as "Storage" and its details show "Detected as Table"

#### Scenario: Removing a tag
- **WHEN** the user removes an object's tag
- **THEN** the object moves to a "Removed" section at the end of the room's object list, and its measurements are no longer shown with the room

#### Scenario: Restoring a tag
- **WHEN** the user chooses Restore on a corrected object
- **THEN** the scanner's original tag is shown again

### Requirement: Object list by tag
The app SHALL list each room's objects grouped by tag, with a count per tag.

#### Scenario: Grouped list
- **WHEN** a room has 4 chairs and 1 table
- **THEN** its object list shows "Chair (4)" and "Table (1)"
