# Spec Delta

## Purpose

Limits the MVP to iPhones with a LiDAR scanner, where measurements can be trusted, and tells users on any other device why the app can't help them yet.

## ADDED Requirements

### Requirement: LiDAR iPhones only
The app SHALL provide its features only on an iPhone whose LiDAR room scanner is supported. The iPhone 16 Pro is the reference device that every manual check uses.

#### Scenario: iPhone 16 Pro
- **WHEN** the app launches on an iPhone 16 Pro
- **THEN** the library opens and Scan is available

### Requirement: Unsupported-device screen
On any other device, including an iPad or an iPhone without LiDAR, the app SHALL open to one screen explaining that Plumb needs an iPhone with a LiDAR scanner, and SHALL offer no other feature.

#### Scenario: iPad Air (M4)
- **WHEN** the app launches on an iPad Air (M4), which has no LiDAR scanner
- **THEN** it shows "Plumb needs an iPhone with a LiDAR scanner" and no library, Scan control or settings

#### Scenario: iPhone without LiDAR
- **WHEN** the app launches on an iPhone that has no LiDAR scanner
- **THEN** it shows the same screen

### Requirement: No camera-only scanning
The app SHALL NOT offer a camera-only or estimated scanning mode on any device.

#### Scenario: No LiDAR
- **WHEN** the device has no LiDAR scanner
- **THEN** no alternative way to capture a room is offered
