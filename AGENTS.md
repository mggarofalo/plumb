# AGENTS.md

This file provides guidance to AI agents working with code in this repository.

## Prerequisites

- Xcode 27 or later (CI pins Xcode 27.2 on GitHub's `xcode-27` image through `DEVELOPER_DIR`; App Store Connect requires the iOS 27 SDK from April 2027). The deployment target stays iOS 26.0. The project uses file-system synchronized groups, so new files under `Plumb/` or `PlumbTests/` join their target without editing `project.pbxproj`.
- An installed iOS simulator runtime with an iPhone device.
- `openspec` CLI (`brew install openspec`).
- For scanning work: a device with a LiDAR scanner. LiDAR, the camera and RoomPlan don't work in the Simulator.

## Development Workflow

### Branching

Single-trunk model: `main` is the only long-lived branch and accepts changes only through pull requests. Cut a short-lived `<type>/<slug>` branch off `main`, open a PR, wait for `Build & Test` to pass, and **squash-merge to `main`**.

Make worktrees under `.worktrees/` (gitignored) with `git cow add -b <type>/<slug> .worktrees/<slug> origin/main` when git-cow is installed, and plain `git worktree add` otherwise. Keep the folder name flat (no `/`).

**Never close or merge a pull request you did not open in the current session.** If a PR looks like a blocker, report it and stop.

Put tests in the same PR as the behaviour they cover.

## Build and Test Commands

```bash
./scripts/test.sh                                   # build + test on the newest iPhone simulator (what CI runs)
PLUMB_SIMULATOR_ID=<udid> ./scripts/test.sh         # pin a simulator
xcodebuild build -project Plumb.xcodeproj -scheme Plumb -destination 'generic/platform=iOS Simulator' -quiet
scripts/import-spike-scans.py <folder>              # import accuracy-spike exports into Fixtures/scans/
```

A simulator test run can take several minutes, longer when it queues behind another agent's run. Run it as a background command and wait for it to finish; a foreground command is killed at 10 minutes.

There are no pre-commit hooks; CI is the gate.

### TestFlight

`.github/workflows/testflight.yml` runs `scripts/testflight.sh` on every push to `main` (and on manual dispatch): it archives the app (through `scripts/archive.sh`), signs it with the Apple Distribution certificate and App Store profile from the repo secrets (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `DIST_CERT_P12_BASE64`, `DIST_CERT_PASSWORD`, `PROFILE_BASE64`), and uploads it to App Store Connect. The build number is the workflow run number. Signing never touches a local keychain.

The `Spike` build configuration is Release plus the `SPIKE` compilation condition, so accuracy-spike code gated `#if DEBUG || SPIKE` ships to TestFlight. Spike builds are uploaded as internal-testing-only, so they can't reach external testers or App Store review. `Release` never defines `SPIKE`.

#### Signed builds on the Mac mini

`scripts/archive-local.sh` archives and exports a signed App Store `.ipa` locally, with the same certificate and profile as CI, from any shell on the mini, including a Rex agent shell with nobody logged in. It doesn't upload. Output goes to `build/archive-local/<build>/`, and local build numbers start with `0.` so they never collide with CI's. It signs through `build-signing` (agent-skills `skills/build-signing`), which runs the build in the user's Background launchd session with a dedicated keychain. Agent shells can't sign directly (`errSecInternalComponent`). The identity is imported into that keychain once by hand (`build-signing import-identity ~/.config/plumb/dist.p12 ~/.config/plumb/dist.p12.pass`). `renew-signing.sh` re-imports it after a renewal. Run it in the background; an archive takes a few minutes.

#### Signing renewal

The distribution certificate and profile last a year. `scripts/renew-signing.sh` renews them when either is within 45 days of expiry: it makes a new certificate and profile through the App Store Connect API (`scripts/asc.py`), rotates `DIST_CERT_P12_BASE64`, `DIST_CERT_PASSWORD` and `PROFILE_BASE64`, runs the TestFlight workflow on `main`, and only after that passes revokes the old certificate. It opens a GitHub issue after a renewal or a failure. `--dry-run` shows what it would do; `--force` renews now. It reads `~/.config/plumb/signing.env` and an Admin-role API key from `~/.appstoreconnect/private_keys/`, and keeps signing material in `~/.config/plumb` — none of it is in git.

On the Mac mini it runs on the 1st of each month from the LaunchDaemon `scripts/launchd/com.mggarofalo.plumb-signing-renew.plist` (log: `~/.local/state/plumb-signing-renew.log`). Install or update it with:

```bash
sudo sh -c 'install -m 644 -o root -g wheel ~michael/Source/plumb/scripts/launchd/com.mggarofalo.plumb-signing-renew.plist /Library/LaunchDaemons/ && launchctl bootout system/com.mggarofalo.plumb-signing-renew 2>/dev/null; launchctl bootstrap system /Library/LaunchDaemons/com.mggarofalo.plumb-signing-renew.plist'
```

## Architecture

- `Plumb/` — the app target (SwiftUI, universal iPhone + iPad, iOS 26.0 deployment target, bundle id `com.mggarofalo.plumb`). Swift 6 language mode with main-actor default isolation.
- `PlumbTests/` — unit tests (Swift Testing), hosted in the app.
- `Plumb.xcodeproj` — hand-maintained Xcode project with a shared `Plumb` scheme. There is no project generator.
- `scripts/test.sh` — picks a simulator and runs `xcodebuild test`; CI and local runs use it.
- `openspec/` — specs and changes (see below). `openspec/config.yaml` is hand-edited; the skills in `.agents/skills/` and the `.claude/skills/openspec-*` symlinks are generated by `openspec init` / `openspec update` — don't hand-edit them.

## Coding Standards

- Follow current Swift and SwiftUI conventions; prefer native controls and platform behaviour over custom UI.
- 4-space indentation, `let` over `var`, `guard` for early exits.
- One primary type per file.
- Add `#Preview` blocks to SwiftUI views.
- Keep domain logic (geometry, measurements, unit conversion) out of views so it can be unit-tested without a device.
- Tests use Swift Testing (`import Testing`, `@Test`, `#expect`).

## Commit Message Convention

[Conventional Commits](https://www.conventionalcommits.org/): `<type>(<scope>): <description>`, with types `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `ci`, `build`, `perf`. The PR title becomes the squash commit, so it follows the same format.

## OpenSpec

Specs live in `openspec/specs/<capability>/spec.md`; proposed changes in `openspec/changes/<change>/`. `openspec/config.yaml` holds the rules every change follows. The OpenSpec skills (`/openspec-propose`, `/openspec-apply-change`, `/openspec-archive-change`, …) are in `.claude/skills/` and `.agents/skills/`; the `openspec` CLI does the same from a shell.

- **Spec before code.** A `feat` or `fix` change that alters behaviour starts with an OpenSpec change (proposal, delta specs, design if needed, tasks) committed on its branch before the implementation. Pure refactoring, docs, tooling, CI and dependency bumps don't need one.
- **Naming.** Name the change `<slug>` (e.g. `room-scanning`), matching the branch `<type>/<slug>` so change, branch and PR line up.
- **Validate.** `openspec validate <change> --strict` passes before the PR is opened.
- **Archive on the branch.** When every task is done, run `openspec archive <change> -y` as the last commit on the implementing branch, before the squash-merge, so code and specs land in one commit. Never archive in a separate PR after merge.
