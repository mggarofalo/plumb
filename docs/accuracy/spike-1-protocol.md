# Spike 1 protocol: scan and tape-measure 5 rooms

Task 1.2 of `openspec/changes/mvp/tasks.md`. You scan 5 rooms 3 times each on the iPhone 16 Pro, tape-measure about 50 things, and bring the files back to the Mac. Plan on 2–3 hours.

## You need

- The iPhone 16 Pro with Plumb installed from TestFlight. Use a build that shows **Accuracy Spike** on its first screen.
- A metal tape measure. Metric is easiest; inches work too.
- The Tailscale app on the iPhone, signed in to the same tailnet as the Mac mini.

## First: check that one scan comes back (finishes task 1.1)

1. Install Plumb from TestFlight and open it.
2. Tap **Accuracy Spike**, type a room name such as `Test` (the footer shows **Saves as test-1**), and tap **Start Scan**. Walk the room, tap **Done**, and wait for the plan. If you start without a name, the scan waits under **Unsaved Scan** until you type one and tap **Save**.
3. Tap **Share 3 Files** → **Tailscale** → the Mac mini (see "Bring the scans back" below).
4. Tell Claude the files are sent. Claude imports them, checks both JSON files and removes the test scan before the real session.

## Each room (do this 5 times)

### Scan it 3 times

1. Set the room up once and leave it that way for all 3 scans: lights on, doors where they usually are.
2. In **Accuracy Spike**, type the room's name. Use the same spelling for all 3 scans; it becomes the scan ID, such as `kitchen-1`.
3. Set **Attempt** to 1, tap **Start Scan**, walk the room slowly with the phone pointed at the walls, and tap **Done**. Wait for the plan.
4. Tap **Next Attempt** and scan again. Repeat for attempt 3.

The app records scan duration, iOS build, device and the phone's thermal state for you. It deliberately shows no lengths, so the tape readings aren't influenced by the scan.

If a scan goes wrong, scan the same attempt number again: the new one replaces it.

The screen stays on while the scanner is open. Every scan's folder keeps an `export-log.txt`; **Share** sends it with the other files. It lists each attempt to encode the raw data (when, how, and whether it worked) and any file that failed and why. The raw data is written first, so it survives a later file failing. If the raw data can't be encoded at all, the scan is still saved and shows **Saved (raw data missing)**; keep going, since the measurements come from `capturedRoom.json`.

### Tape-measure it

Aim for these totals across the 5 rooms: **30 walls, 10 doors or windows (width and height), 5 ceilings**. That's about 6 walls, 2 doors or windows and 1 ceiling per room.

| Kind (`kind` column) | What to measure |
|---|---|
| `wall_length` | Corner to corner, about 1 m (3 ft) above the floor, tape level and straight |
| `door_width`, `door_height` | Inside the frame: jamb to jamb, and floor to the top of the opening |
| `window_width`, `window_height` | Inside the frame, where the wall surface stops |
| `ceiling_height` | Floor to ceiling, away from beams and light fittings |

For every item:

1. Measure it and write down the reading (`tape_1`).
2. Unhook the tape, measure again from scratch, and write down the second reading (`tape_2`).
3. If the two differ by more than 1 cm (3/8″), measure it twice more and keep the new pair.

### Match each item to the scans' labels

Open **Saved Scans** → the room's scans (`kitchen-1`, `kitchen-2`, `kitchen-3`). Each plan labels walls `W1`, `W2`…, doors `D1`…, windows `Win1`… and openings `O1`…. The numbering differs between scans, so look the item up in each one and fill `scan_1_label`, `scan_2_label` and `scan_3_label`. Write `-` if a scan missed the item, and `-` for ceilings.

## The CSV

Fill in `docs/accuracy/spike-1.csv` (Numbers or any text editor), one row per measured item:

| Column | Example | Notes |
|---|---|---|
| `room` | `kitchen` | The scan ID without the attempt number |
| `subject` | `wall behind sink` | Your own words, so the item can be found again |
| `kind` | `wall_length` | From the table above |
| `scan_1_label` … `scan_3_label` | `W3`, `W1`, `W4` | From each scan's plan |
| `tape_1`, `tape_2` | `342.5` or `134 7/8` | Decimal, or inches with a fraction |
| `unit` | `cm` or `in` | |
| `notes` | `skirting board in the way` | Optional |

Scan duration, iOS build and thermal state don't go here: `docs/accuracy/spike-1-scans.csv` is rebuilt from the scans themselves.

## Bring the scans back to the Mac

When all 15 scans are done, open **Accuracy Spike** and tap **Share All Scans** under Saved Scans. It shares every scan's files at once (3 per scan).

**Taildrop (recommended).** In the share sheet, tap **Tailscale** and pick the Mac mini. The files wait in the mini's Taildrop inbox until someone collects them. Then tell Claude they're sent, and Claude runs this on the mini:

```sh
inbox=~/plumb-inbox/$(date +%Y%m%d-%H%M%S)   # a new, empty folder each time
mkdir -p "$inbox"
tailscale file get "$inbox"
scripts/import-spike-scans.py "$inbox"
```

**iCloud Drive (fallback).** If Tailscale isn't available, tap **Save to Files** → iCloud Drive, into a new folder such as `plumb-spike-1`. Tell Claude the folder name, and Claude runs `scripts/import-spike-scans.py` on that folder once it has synced to the mini.

AirDrop isn't recommended, because the mini is headless.

The import script files each scan under `Fixtures/scans/<scan-id>/` and rebuilds `docs/accuracy/spike-1-scans.csv`. If a scan was sent twice, the newer copy wins.

Also send Claude the filled-in `spike-1.csv`, or its rows. Claude checks that every scan decodes and every CSV row is complete, and commits them.
