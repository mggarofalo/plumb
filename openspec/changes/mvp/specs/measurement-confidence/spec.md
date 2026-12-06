# Spec Delta

## Purpose

Gives every measurement an honest error range and a grade, checks whether a room's walls fit together, and lets the user verify any number with a tape measure.

## ADDED Requirements

### Requirement: Tolerance rule
Every measurement SHALL carry a tolerance from a published, versioned rule. Version 1, whose constants are hypotheses until the accuracy spike fits them: ±(2 cm + 0.5% of the length) on a high-confidence surface, doubled for medium and tripled for low confidence, ×1.5 for each penalty, and never under ±5 cm for objects.

#### Scenario: High-confidence wall
- **WHEN** a high-confidence wall with no penalties measures 3.42 m
- **THEN** its tolerance is ±3.71 cm, shown rounded up as "± 4 cm"

#### Scenario: Medium-confidence wall
- **WHEN** a medium-confidence wall with no penalties measures 3.42 m
- **THEN** its tolerance is ±7.42 cm, shown as "± 8 cm"

#### Scenario: Object minimum
- **WHEN** a high-confidence object is 0.50 m wide
- **THEN** its width tolerance is ±5 cm

### Requirement: Penalties
The rule SHALL penalise a measurement when its surface has an incomplete edge, the scan ran longer than 5 minutes, the scan had a low-light warning, the measured span exceeds 4 m, or the room fails its closure check, and SHALL list the reasons with the measurement.

#### Scenario: Long wall
- **WHEN** a high-confidence wall measures 5.00 m and no other penalty applies
- **THEN** its tolerance is ±6.75 cm, shown as "± 7 cm", with the reason "longer than 4 m"

#### Scenario: Ceiling height with incomplete top edges
- **WHEN** the walls used for ceiling height have incomplete top edges
- **THEN** the ceiling height is penalised with the reason "top edges incomplete"

### Requirement: Grades
Every measurement SHALL have one grade: Verified when a tape value agrees with the scan (see reference checks), Check when any penalty applies or the surface is low confidence, otherwise Good.

#### Scenario: Viewing a grade
- **WHEN** the user taps a high-confidence 3.42 m wall with no penalties
- **THEN** the app shows "3.42 m ± 4 cm · Good"

#### Scenario: Penalised measurement
- **WHEN** any penalty applies to a measurement
- **THEN** it is shown with "≈", its tolerance and "· Check", and its reasons are listed

### Requirement: Room closure check
The app SHALL check each room's walls for closure: the wall outline's largest gap must be at most 10 cm and the floor area must be within 5% of the area the walls enclose (both thresholds hypotheses until the spike). A failure SHALL penalise all of the room's measurements.

#### Scenario: Walls don't close
- **WHEN** the wall outline has a 25 cm gap
- **THEN** every measurement in the room is graded Check with the reason "walls don't close", and the scan's quality summary reports the failure

#### Scenario: Walls close
- **WHEN** the largest gap is 4 cm and the areas differ by 2%
- **THEN** the closure check passes and adds no penalty

### Requirement: Tape-measure reference checks
The app SHALL let the user enter a tape-measured value for any measurement, in the current unit, and SHALL grade it Verified when the difference is within the measurement's tolerance plus the tape reading error. Tape reading error is ±0.5 cm, a hypothesis until the accuracy spike measures it.

#### Scenario: Agreeing reference
- **WHEN** a wall shows 3.42 m ± 4 cm (tolerance 3.71 cm) and the user enters 3.44 m
- **THEN** the difference of 2 cm is within 4.21 cm (3.71 cm + 0.5 cm), and the wall shows "3.44 m · Verified" with "scan 3.42 m" beside it

#### Scenario: Agreement only within tape reading error
- **WHEN** a wall shows 3.42 m ± 4 cm (tolerance 3.71 cm) and the user enters 3.461 m
- **THEN** the difference of 4.1 cm exceeds the tolerance but is within 4.21 cm, so the wall is graded Verified

### Requirement: Disagreeing references do not rescale
When a reference differs from the scan by more than the tolerance plus the tape reading error, the app SHALL show the difference and suggest a rescan, and SHALL NOT change any other measurement.

#### Scenario: Disagreeing reference
- **WHEN** a wall shows 3.42 m ± 4 cm and the user enters 3.58 m
- **THEN** the difference of 16 cm exceeds 4.21 cm, the app shows "Scan is 16 cm short. Consider rescanning.", the wall is graded Check with that reason, and every other measurement in the room is unchanged

### Requirement: Reference check log
The app SHALL keep every reference check with the scanned value, tolerance and tape reading error at the time it was entered, and SHALL list all checks, with their differences, in an accuracy log.

#### Scenario: Rule change after a check
- **WHEN** a check compared tape 3.44 m with scan 3.42 m and a later rule version computes the wall as 3.43 m
- **THEN** the accuracy log still shows "tape 3.44 m, scan 3.42 m, +2 cm", and the wall itself shows the current value

#### Scenario: Deleting a check
- **WHEN** the user deletes a reference check
- **THEN** it leaves the accuracy log and the measurement returns to the grade it would have without it
