# Proposal

## Why

The owner wants to scan their house room by room on an iPhone 16 Pro and get measurements they can trust. Existing LiDAR apps give one number with no error range, lose scans, and lock results behind subscriptions. Plumb is built on Apple's room scanner and adds what those apps lack: it never loses a scan, it gives every number a tolerance and a grade, any number can be checked against a tape measure, and everything stays on the device.

## What Changes

The first behaviour of the app, built on the empty skeleton now on `main`:

- **Scan:** capture one room per session with crash-safe saving and a quality summary before the user keeps the scan.
- **Review:** every successful scan gets room, wall, opening and object measurements, each with a tolerance and a grade (Verified, Good or Check). The user can enter a tape-measured value to verify any of them.
- **Group:** organise scans as Home → Room → Scans, with an optional floor label per room; move scans and rooms.
- **Name:** suggest each room's name from the scan, accept it in one tap, rename at any time.
- **Auto-tag:** tag every detected object, show the scanner's confidence, and let the user correct a tag.
- **Delete:** delete a scan, room or home after a confirmation that names what goes.
- **Units:** one global choice of metres or feet, defaulting to the device locale.
- **Devices:** iPhone-only MVP. On a device without LiDAR (for example the owner's iPad Air M4), the app opens to a screen explaining that scanning needs LiDAR.

Tolerance figures in these specs are **hypotheses**. The first task group is an accuracy spike on the iPhone 16 Pro that fits them against a tape measure (allowing for the tape's own reading error); the specs are updated with the fitted values before feature work starts.

**On-disk format:** this change introduces Plumb's first saved-scan format (a per-scan bundle, described in design.md). There are no existing saved scans to migrate.

### Out of scope

- Stitched multi-room or whole-floor plans; rooms are grouped as a list.
- Sync, accounts, cloud processing, subscriptions. No network use at all.
- Any useful iPad experience, including import of scans; sync to iPad comes after the MVP.
- Export other than sharing a scan's 3D model (USDZ) through the share sheet.
- Editing wall geometry, rescaling a room from a reference, point-to-point measuring.
- Camera-only scanning on devices without LiDAR.
- Undo or "Recently Deleted" for deletes.
- A custom object classifier; tags come from the room scanner's own categories.

## Capabilities

### New Capabilities

- `room-capture`: capturing one room per session, crash-safe hand-off of raw scan data, capture-time warnings, failed-scan handling and the pre-save quality summary.
- `scan-storage`: what is kept per scan on the device, offline-only operation, deletion with confirmation, orphan cleanup and per-scan provenance.
- `home-organization`: the Home → Room → Scans hierarchy, floor labels, primary scan per room, moving scans and rooms.
- `scan-review`: the room screen: measurement list, top-down plan with wall lengths, 3D model view and sharing the model.
- `room-naming`: suggested room names, duplicate numbering, renaming, and never leaving a room unnamed.
- `object-tagging`: readable tags for detected objects, confidence display, user corrections and the per-room object list.
- `measurements`: which measurements every scan produces and where they come from.
- `measurement-confidence`: tolerance and grade for every measurement, the room closure check, and tape-measure reference checks.
- `unit-preferences`: metres or feet, locale default, formatting, and display resolution tied to tolerance.
- `device-support`: which devices may scan and what the app shows on a device without LiDAR.

### Modified Capabilities

None; there are no existing specs.

## Impact

- New code in the `Plumb` app target, plus a new local Swift package for the pure measurement domain (see design.md).
- New system frameworks: RoomPlan, ARKit (through RoomPlan), SwiftData. No third-party dependencies.
- Info.plist gains a camera usage description.
- CI is unchanged: hosted simulators can't scan, so capture behaviour is proven by tests on saved scan fixtures plus manual checks on the iPhone 16 Pro.
