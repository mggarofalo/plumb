# Tasks

## 1. Spike 1: accuracy on the iPhone 16 Pro (before any feature work)

- [x] 1.1 Add a Debug-only spike screen that runs `RoomCaptureView` for one room and shares `capturedRoomData.json` and `capturedRoom.json` through the share sheet; verify by making one scan on the iPhone 16 Pro and opening both exported files on the Mac (code done; the on-device check is step "First: check that one scan comes back" in `docs/accuracy/spike-1-protocol.md`)
- [ ] 1.2 Manual on-device check (iPhone 16 Pro): scan 5 rooms 3 times each and tape-measure about 30 walls, 10 door/window widths and heights, and 5 ceiling heights, reading each twice and re-measuring when the readings differ by more than 1 cm; record both tape readings, room, iOS build and scan duration in `docs/accuracy/spike-1.csv` and commit the 15 scans' JSON as fixtures under `Fixtures/scans/` at the repository root (shared by package and app tests); verify the CSV has a row for every measured subject and every fixture decodes (task 2.3)
- [ ] 1.3 Analyse the spike in `docs/accuracy/spike-1.md`: tape reading error from the paired readings, scan error against the mean tape reading by span, systematic bias (including whether the iOS 26.4 under-reading report reproduces), whether RoomPlan confidence predicts error, closure gaps, section-label frequency and thermal warnings; verify the document states a fitted value or a keep-the-hypothesis decision for every constant in design.md §5
- [ ] 1.4 Update the `measurements`, `measurement-confidence` and `unit-preferences` specs and design.md §5 with the fitted tolerance constants, tape reading error, accuracy targets and closure thresholds, recomputing every scenario figure; verify `openspec validate mvp --strict` passes

## 2. Spikes 2-4: crash safety, decoding, naming signal

- [ ] 2.1 Manual on-device check (iPhone 16 Pro), using the spike screen extended to write raw data before `RoomBuilder`: kill the app during a 6-minute scan and again during room building, relaunch, rebuild from the saved raw data; record the outcome in `docs/accuracy/spike-2.md`. First read the spike's `export-log.txt` raw-data attempts: if `CapturedRoomData` encodes in no strategy, record that and redesign recovery before this check (design.md, Risks)
- [ ] 2.2 Count how often the spike scans carry a correct room-type section label, and record it in `docs/accuracy/spike-1.md`; verify the count is stated per room
- [ ] 2.3 Add an app unit test that decodes every spike fixture as `CapturedRoom` and `CapturedRoomData` on the iOS simulator, with the spike's non-finite number strings ("NaN", "Infinity", "-Infinity"; `SpikeScan.decoder()`); verify it passes in `./scripts/test.sh`
- [ ] 2.4 Remove the spike screen, keeping only what tasks 4 and 5 reuse; verify the Release build contains no spike code (`./scripts/test.sh` passes and `rg -n Spike Plumb/` finds nothing)

## 3. Project structure (no behaviour change)

- [ ] 3.1 Create the `PlumbDomain` local Swift package (iOS 26 / macOS 26, Swift 6) with one trivial test, link it from the `Plumb` target, and run `swift test --package-path PlumbDomain` from `scripts/test.sh`; verify CI runs both and passes
- [ ] 3.2 Make `scripts/test.sh` fail when any Swift file outside `Plumb/Capture/` imports RoomPlan; verify by adding a temporary import elsewhere and seeing the script fail
- [ ] 3.3 Add a `PlumbUITests` target to the project and the shared scheme with one launch test; verify `./scripts/test.sh` runs it
- [ ] 3.4 Update AGENTS.md (architecture, test commands, the RoomPlan import rule); verify the commands it lists run as written

## 4. Domain: geometry, measurements and confidence (`PlumbDomain`)

- [ ] 4.1 Define `RoomGeometry` (walls, openings, floor polygon, objects, confidence, completed edges, section label, `formatVersion`) as Codable value types with a JSON round-trip test
- [ ] 4.2 Implement `MeasurementEngine` for room area, perimeter, bounding length × width, ceiling height and wall length/height, with the `measurements` spec's rectangular and L-shaped scenarios as tests
- [ ] 4.3 Add opening width/height/sill height and object bounding boxes to the engine, with the window and object scenarios as tests
- [ ] 4.4 Implement `ToleranceRule` v1 (as fitted in 1.4) with penalties and reasons, with every `measurement-confidence` tolerance and penalty scenario as a test
- [ ] 4.5 Implement `ClosureCheck` and grade assignment (Verified, Good, Check), with the closure and grade scenarios as tests, including the spike fixtures' observed closure results
- [ ] 4.6 Implement reference-check evaluation (agree within tolerance plus tape reading error, disagree with signed difference, no rescale) with the agreeing, tape-error-only, disagreeing and rule-change scenarios as tests
- [ ] 4.7 Implement `LengthFormatter` (metric, feet and fractional inches, area, tolerance-driven step, tolerance rounding) with every `unit-preferences` format and resolution scenario as a test
- [ ] 4.8 Implement `RoomNameSuggester` and tag labels, with every `room-naming` suggestion/numbering scenario and the `object-tagging` label scenarios as tests

## 5. Capture adapter (`Plumb/Capture/`)

- [ ] 5.1 Implement `RoomGeometryConverter` (`CapturedRoom` → `RoomGeometry`) with unit tests that convert every spike fixture and match its spot-checked wall lengths from the CSV
- [ ] 5.2 Implement `RoomCaptureProvider` over `RoomCaptureSession` (start, stop, warnings, raw data on Done, build) behind a protocol, with a fake provider used by later feature tests

## 6. Persistence (`Plumb/Persistence/`)

- [ ] 6.1 Add the SwiftData models (Home, Room, Scan, TagOverride, ReferenceCheck) following design.md §3, with a test that the schema has no unique constraints and no required attribute without a default
- [ ] 6.2 Implement the bundle store: pending directory, atomic file writes, single rename into place, then the record insert; test the `scan-storage` saved and write-failure scenarios with a temporary directory
- [ ] 6.3 Implement launch recovery detection and orphan cleanup; test the orphan, pending-kept and decline-recovery scenarios
- [ ] 6.4 Implement `ScanRepository` operations: create/rename/delete home (always one home), move scan, move room, primary-scan rules, cascade delete that removes files; test the `home-organization` and `scan-storage` deletion scenarios

## 7. App shell and device gate

- [ ] 7.1 Implement `DeviceCapability` and the root gate showing `UnsupportedDeviceView` when the device is not a LiDAR iPhone, with unit tests for each combination and a UI test on an iPad simulator for the `device-support` scenarios
- [ ] 7.2 Add the Debug-only `-PlumbFixtureLibrary` launch argument that seeds spike fixtures and a scanning-capable capability; verify with a unit test that Release ignores it
- [ ] 7.3 Create "My Home" on first launch; UI test for the first-launch scenario

## 8. Scanning (`Features/Scanner`)

- [ ] 8.1 Build the scan flow (start from a room or home, capture, Done) on `RoomCaptureProvider`; feature tests with the fake provider cover one-room-per-session and the failed-scan scenario
- [ ] 8.2 Show capture warnings (5 minutes, low light, thermal) and record them on the scan; tests with the fake provider
- [ ] 8.3 Build the quality summary (duration, warnings, surfaces needing checks, closure) with Keep and Rescan, and the second-scan "make primary?" prompt; tests with the fake provider
- [ ] 8.4 Build the launch "Finish processing N scans" offer with Finish and Discard; tests with seeded pending data
- [ ] 8.5 Add the camera usage description to the Info.plist settings
- [ ] 8.6 Manual on-device check (iPhone 16 Pro): scan a room end to end, see the 5-minute warning, kill the app during building and recover the scan; record the results in the PR

## 9. Library and organisation (`Features/Library`)

- [ ] 9.1 Build the home list and room list (floor-label grouping, "No scan yet" rooms), with UI tests for the floor-label scenarios
- [ ] 9.2 Build create/rename/delete home and room, and move scan/room, with delete confirmations naming exact counts; UI tests for the "Delete Kitchen and its 2 scans?" and cancel scenarios
- [ ] 9.3 Build the name step after a first scan (suggestion, one-tap accept, typed name, empty-name keeps previous) and rename; UI tests for the `room-naming` accept/rename/clear scenarios

## 10. Review (`Features/Review`)

- [ ] 10.1 Build the room screen's measurement list and measurement details, with UI tests for the `scan-review` list and details scenarios using fixture scans
- [ ] 10.2 Build tape-value entry in the current unit and the agree/disagree results; UI tests for the `measurement-confidence` reference scenarios
- [ ] 10.3 Build the top-down plan with wall length labels and tap-to-select; UI test that labels match the list
- [ ] 10.4 Build the 3D model view and USDZ sharing named after the room; UI test that Share presents the share sheet
- [ ] 10.5 Build the object list grouped by tag with confidence marks, tag change/remove/restore; UI tests for the `object-tagging` scenarios
- [ ] 10.6 Show scan details (device, OS, duration, warnings, rule and engine version); UI test for the provenance scenario

## 11. Settings (`Features/Settings`)

- [ ] 11.1 Build the Metres/Feet setting with the locale default, with unit tests for the US and German defaults and a UI test that switching redraws an open room
- [ ] 11.2 Build the accuracy log (all reference checks with differences, delete a check); UI tests for the log and delete scenarios

## 12. Integration

- [ ] 12.1 Manual on-device check (iPhone 16 Pro) in airplane mode: scan, name, group, tag, verify a wall with a tape, switch units, share a model and delete a room; record the results in the PR
- [ ] 12.2 Manual check on the iPad Air (M4), if available: the app opens to the unsupported-device screen; record the result in the PR

## Workflow follow-up

- Archive the change on its implementing branch as the last commit before squash-merge (`openspec archive mvp -y`).
