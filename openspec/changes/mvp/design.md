# Design

## Context

`main` holds an empty universal SwiftUI app (iOS 26.0, Swift 6, main-actor default isolation) with one hosted unit-test target and CI on GitHub's `macos-26` simulators. Hosted simulators can't scan: `RoomCaptureSession.isSupported` is false there, as it is on any device without LiDAR. The owner's scanning device is an iPhone 16 Pro.

Apple's RoomPlan does the capture. Since iOS 17 it reports walls, doors, windows, openings, floors, objects (16 categories with some attributes), room-type sections, per-surface confidence and completed edges. `CapturedRoom` and the raw `CapturedRoomData` are Codable, and raw data can be built into a room later with `RoomBuilder`. RoomPlan has gained no public API since iOS 17, so the design keeps it at arm's length.

## Goals / Non-Goals

**Goals:**
- Only one part of the code knows about RoomPlan. Everything that computes a number is plain Swift that tests run quickly, without a simulator.
- One authoritative representation per fact: geometry lives in `geometry.json`, and measurements are always derived from it.
- Every manual check that needs real hardware is named as such and runs on the iPhone 16 Pro.

**Non-Goals:**
- Any shared coordinate space between rooms (`ARWorldMap`, `StructureBuilder`).
- CloudKit sync. The model only avoids choices that would block it later.
- An iPad layout.

## Decisions

### 1. Modules: one local package for the domain, folders for the rest

```
+-------------------------- Plumb app target ---------------------------+
|                                                                       |
|  Features/  Library  Scanner  Review  Settings  Unsupported (SwiftUI) |
|      |          |                                                     |
|      v          v                                                     |
|  Persistence/ (SwiftData + bundle files)     Capture/ (RoomPlan only) |
|      |                                           |                    |
+------|-------------------------------------------|--------------------+
       v                                           v
+----------------------- PlumbDomain (local Swift package) -------------+
|  RoomGeometry  MeasurementEngine  ToleranceRule  ClosureCheck         |
|  ReferenceCheck evaluation  LengthFormatter  RoomNameSuggester  Tags  |
|  (Foundation only: no RoomPlan, SwiftData, SwiftUI or UIKit)          |
+-----------------------------------------------------------------------+
```

- **`PlumbDomain`** is a local Swift package in `PlumbDomain/`, linked by the app. Its tests run with `swift test --package-path PlumbDomain` on the Mac, in seconds. The package boundary enforces "no RoomPlan here" by construction.
- **`Capture/`** in the app target is the only place that imports RoomPlan. It exposes a small `RoomCaptureProvider` protocol (start, stop, events: warnings, finished raw data) and a `RoomGeometryConverter` (`CapturedRoom` → `RoomGeometry`). `scripts/test.sh` fails if any Swift file outside `Plumb/Capture/` imports RoomPlan.
- **`Persistence/`** owns the SwiftData models and the bundle file store, behind one `ScanRepository`.
- **`Features/`** holds SwiftUI only. Views call the repository and the domain; they compute nothing themselves.

*Alternatives:*
- Four separate packages: more ceremony than one person needs now.
- Everything in the app target: domain tests would need the simulator, and nothing would stop RoomPlan types leaking into the domain.

### 2. Scan bundle and write order

Each scan is a directory `Application Support/Scans/<scan-id>/`:

| File | Written | Purpose |
|---|---|---|
| `capturedRoomData.json` | first, the moment the user taps Done | raw data, so processing can be retried |
| `capturedRoom.json` | after `RoomBuilder` succeeds | RoomPlan's own result, for re-deriving geometry later |
| `geometry.json` | after conversion | **the only input to measurements**; our own format with `formatVersion: 1` |
| `room.usdz` | after export (parametric) | 3D view and sharing |
| `thumbnail.png` | last | library thumbnail |

- Raw data is first written to `Scans/Pending/<scan-id>/`. The whole bundle is assembled there, each file written with `.atomic`, then the directory is moved into `Scans/` with one rename. Only after that rename is the SwiftData `Scan` record inserted and saved.
- Launch recovery: any directory in `Pending/` that holds `capturedRoomData.json` triggers the "Finish processing" offer. Any directory in `Scans/` with no record is an orphan and is deleted.
- Not stored: point clouds, meshes, depth frames, computed measurements.

*Alternative:* store geometry only in SwiftData. Rejected: the files are the durable artefact, and keeping geometry next to the raw data makes a bundle self-contained for later export or sync.

### 3. Data model (SwiftData)

`Home`, `Room`, `Scan`, `TagOverride` and `ReferenceCheck`, as in the synthesis:
- `Room` has `name`, `floorLabel?`, `sortOrder` and `primaryScanID`.
- `Scan` has `createdAt`, `duration`, `deviceModel`, `osVersion`, `warnings` and `bundleID`.
- `TagOverride` has `objectID` and either a category or removed.
- `ReferenceCheck` has `subjectID`, `subjectKind`, `measuredMeters`, `scannedMetersAtCheck`, `toleranceMetersAtCheck`, `tapeErrorMetersAtCheck` and `createdAt`.

There is no Measurement or Floor entity.

- **CloudKit-compatible by construction:** no unique constraints, every attribute optional or defaulted, and every relationship optional with an inverse. This was a requirement in the synthesis. It moved here because it isn't behaviour a user can observe, and it costs nothing now.
- Deletes cascade from Home to Room to Scan to overrides and checks. `ScanRepository.delete` removes bundle directories after the SwiftData save succeeds. A crash between the two leaves an orphan, which launch cleanup removes.
- The unit preference is `@AppStorage("unitSystem")`, unset until the user changes it, so the locale default applies until then.

### 4. Measurement engine

`MeasurementEngine.measure(geometry:, overrides:, checks:, rule:) -> RoomMeasurements` is a pure function with `engineVersion` and `rule.version`.

- **Floor area and perimeter** come from the floor polygon. Without a floor polygon, they come from the polygon formed by wall base lines.
- **Length × width** is the floor polygon's minimum-area bounding rectangle.
- **Ceiling height** is the median wall height.
- **Opening sill height** is the opening's bottom edge minus the floor height.
- **Objects** use their bounding-box dimensions.

### 5. Tolerance rule, version 1 (constants are hypotheses)

- Base: `T = 0.02 m + 0.005 × L`.
- Confidence multiplier: high ×1, medium ×2, low ×3.
- Each penalty multiplies by 1.5. Penalties: incomplete edge, scan over 5 min, low-light warning, span over 4 m, closure failure.
- Objects: `max(T, 0.05 m)`.
- Area: relative tolerance = sum of the relative tolerances of the bounding length and width. Perimeter: root-sum-square of wall tolerances.
- Closure: largest gap between consecutive wall endpoints ≤ 0.10 m, and |floor area − wall-enclosed area| ≤ 5%.
- Tape reading error: ±0.005 m. A reference check agrees when |tape − scan| ≤ T + tape reading error. The user measures with a tape, not a laser, so the reference itself has error: hook play, sag over long spans, and reading the mark. Ignoring it would mark good scans as disagreeing.

All constants live in one `ToleranceRule` value with a `version`. The accuracy spike (tasks group 1) replaces them and updates the specs. The spike's ground truth is a tape measure: every subject is read twice, the mean is the reference, and the spread between readings estimates the tape reading error. A subject whose two readings differ by more than 1 cm is measured again. Whether RoomPlan confidence predicts error is measured there too. If it doesn't, the confidence multiplier becomes 1 and grades rely on the penalties alone. That would be a spec change, made in the same task.

### 6. Formatting

`LengthFormatter` converts metres with Foundation's `Measurement<UnitLength>`, then rounds to the step that the tolerance sets (see `unit-preferences`). Imperial output (`11′ 3½″`) is built by hand, because Foundation has no feet-and-fractional-inches style. Areas use `UnitArea`.

### 7. Naming and tags

- **`RoomNameSuggester`** is a pure function of: section label, object categories and existing names in the home.
- Object rules:
  - toilet or bathtub → Bathroom
  - bed → Bedroom
  - stove, oven or refrigerator → Kitchen
- **Tag labels** combine an attribute word with the category name (for example "L-shaped sofa"). Overrides apply at read time, and the original category always stays in `geometry.json`.

### 8. Device gate

At launch the root view checks `RoomCaptureSession.isSupported && UIDevice.current.userInterfaceIdiom == .phone`. If the check fails, it shows only `UnsupportedDeviceView`. The SwiftData container and the library are never created there. The check sits behind a `DeviceCapability` value, so tests can inject it. The "iPhone-only" part comes from the user's decision for the MVP. An iPad Pro, which has LiDAR, also gets the unsupported screen. Supporting it is deferred: the owner has no iPad Pro to test with, so it is untested and out of scope until one is available.

### 9. How behaviour is verified

| Area | How |
|---|---|
| Domain (measurements, tolerance, closure, formatting, naming, tags) | `swift test` in `PlumbDomain`, using synthetic geometry and real fixtures from the spike |
| `CapturedRoom` → `RoomGeometry` conversion | app unit tests that decode spike fixture JSON (decoding works without LiDAR; verified in task 2.3) |
| Persistence (bundles, recovery, orphans, cascade delete) | app unit tests with an in-memory container and a temporary directory |
| Library, review, naming, tagging, settings, delete confirmation, unsupported screen | a `PlumbUITests` target. In Debug builds only, the launch argument `-PlumbFixtureLibrary` seeds fixture scans and injects a scanning-capable `DeviceCapability`, so these flows run on simulators. The unsupported screen is tested without that argument, on an iPad simulator. |
| Scanning, warnings, recovery after a kill, real accuracy | manual on-device checks on the iPhone 16 Pro, listed as tasks |

## Risks / Trade-offs

- **[Tape-measure ground truth is too noisy to fit ±3 cm targets]** → Two readings per subject, re-measure when they differ by more than 1 cm, and report the tape spread next to every fitted constant. If the tape spread is comparable to the scan error, the spike says so instead of over-fitting.
- **[RoomPlan accuracy on the iPhone 16 Pro is worse than the targets, or has an iOS 26.x regression]** → The spike runs before any feature work and fits tolerances to measured error. If errors are routinely above 3 cm, the promise becomes "verify one wall per room" and the specs change before code.
- **[RoomPlan confidence doesn't predict error]** → The spike tests this, and the design above says what changes.
- **[`CapturedRoomData` can't be encoded at all]** → On iOS 27.3 (build 24C5049f) the spike's raw data threw `EncodingError.invalidValue(CapturedRoomData, codingPath: [], "Invalid data")` from RoomPlan's own `encode(to:)`, while `CapturedRoom` encoded fine. Others have reported the same error since iOS 17.4. The spike now tries encoding inside `captureView(shouldPresent:)` and at save time, in JSON and binary plist, and logs each attempt. If none works, crash safety can't rely on raw data on disk: the scan is saved without it (`room-capture`, "Raw scan data can't be encoded"), and task 2.1 must find another way, such as building the room in the same session and writing `capturedRoom.json` first.
- **[`CapturedRoom` JSON stops decoding on a future iOS]** → Measurements read only `geometry.json`, which we own. Raw data is kept for re-processing.
- **[Section labels are rarely set in single-room scans]** → The object-based name fallback. The spike records how often labels appear.
- **[Hand-maintained Xcode project gets a new package and UI-test target]** → It uses file-system synchronized groups, so only target-level edits are needed. Each is checked by `./scripts/test.sh` in CI.
- **[Debug-only fixture launch argument leaks into Release]** → It is compiled under `#if DEBUG`, and a unit test asserts that Release ignores it.
- **[Thermal throttling on long scans]** → The warning in `room-capture`. The spike notes whether 5 minutes is the right threshold.

## Migration Plan

None. This is the first saved format. `geometry.json` carries `formatVersion: 1` so a later change can migrate it.

## Open Questions

- Should regions with the UK measurement system default to Feet (rooms are often quoted in feet there)? This can be changed later without affecting the approach.
- Is a 3D model shown with RoomPlan's parametric USDZ good enough, or does it need materials? This is cosmetic and can wait until after the MVP.
