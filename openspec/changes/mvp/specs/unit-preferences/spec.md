# Spec Delta

## Purpose

Shows every length and area in the user's choice of metres or feet, never more precisely than the measurement deserves.

## ADDED Requirements

### Requirement: One global unit choice
The app SHALL offer one setting, Metres or Feet, applied to every screen, and SHALL default it from the device's measurement system: Feet for the US system, Metres otherwise.

#### Scenario: US locale
- **WHEN** the app first launches with the region set to United States
- **THEN** the unit setting is Feet

#### Scenario: Metric locale
- **WHEN** the app first launches with the region set to Germany
- **THEN** the unit setting is Metres

### Requirement: Stored in metres, converted for display
The app SHALL store every length in metres and convert only for display, so changing the unit changes no stored data and redraws every visible screen at once.

#### Scenario: Switching units
- **WHEN** the user switches from Feet to Metres while a room is open
- **THEN** every measurement on screen redraws in metres, and switching back shows the original values unchanged

### Requirement: Display formats
Metric lengths SHALL be shown in metres to two decimals and areas in m² to one decimal. Imperial lengths SHALL be shown as feet and fractional inches and areas in whole ft². Tolerances SHALL use the same unit as their value.

#### Scenario: Imperial length
- **WHEN** a high-confidence wall of 3.429 m (tolerance ±3.71 cm) is shown in Feet
- **THEN** it reads "11′ 3″ ± 1½″"

#### Scenario: Metric length
- **WHEN** the same wall is shown in Metres
- **THEN** it reads "3.43 m ± 4 cm"

#### Scenario: Area
- **WHEN** a floor area of 12.0 m² is shown in Feet
- **THEN** it reads "129 ft²"

### Requirement: Resolution never finer than tolerance
The app SHALL round each displayed value to a step set by its tolerance: 1 cm and ½″ when the tolerance is at most ±5 cm, otherwise 5 cm and whole inches. Tolerances SHALL always be rounded up to whole centimetres or half inches.

#### Scenario: Wide tolerance
- **WHEN** a 3.437 m measurement has a tolerance of ±12 cm
- **THEN** it reads "3.45 m ± 12 cm" in Metres and "11′ 3″ ± 5″" in Feet

#### Scenario: Narrow tolerance
- **WHEN** a 2.004 m measurement has a tolerance of ±3 cm
- **THEN** it reads "2.00 m ± 3 cm" in Metres and "6′ 7″ ± 1½″" in Feet
