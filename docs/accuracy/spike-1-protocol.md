# Spike 1 protocol: scan and tape-measure 5 rooms

Task 1.2 of `openspec/changes/mvp/tasks.md`. You scan 5 rooms 3 times each on the iPhone 16 Pro, tape-measure about 50 things, and bring the files back to the Mac. Plan on 2–3 hours.

## You need

- The iPhone 16 Pro and its USB-C cable.
- A metal tape measure. Metric is easiest; inches work too.
- This repository on the Mac mini.

## One-time setup (about 15 minutes)

1. **Create an App Store Connect API key.** In App Store Connect, go to Users and Access → Integrations → App Store Connect API → Team Keys and generate a key with the **Admin** role (signing from the command line registers the phone and creates a profile, which needs Admin). Download the `.p8` file; Apple lets you download it only once. Note the **Key ID** and the **Issuer ID** shown above the key list.
2. **Put the key on the Mac:**
   ```sh
   mkdir -p ~/.appstoreconnect/private_keys
   mv ~/Downloads/AuthKey_<KEYID>.p8 ~/.appstoreconnect/private_keys/
   chmod 600 ~/.appstoreconnect/private_keys/AuthKey_<KEYID>.p8
   ```
3. **Find your team ID** at developer.apple.com → Account → Membership details (10 characters).
4. **Write the signing settings** to `~/.config/plumb/signing.env`. This file lives outside the repository; never commit it.
   ```sh
   mkdir -p ~/.config/plumb
   cat > ~/.config/plumb/signing.env <<'END'
   DEVELOPMENT_TEAM=<TEAMID>
   ASC_KEY_ID=<KEYID>
   ASC_ISSUER_ID=<ISSUER-UUID>
   END
   chmod 600 ~/.config/plumb/signing.env
   ```
   The install script also reads these three from the environment, and `ASC_KEY_PATH` if the key is somewhere else.
5. **Connect the phone.** Plug it into the Mac mini, unlock it and tap **Trust**, then enter the passcode. `xcrun devicectl list devices` should now list it. If it shows as unpaired, run `xcrun devicectl manage pair --device <name>`.
6. **Turn on Developer Mode** on the phone: Settings → Privacy & Security → Developer Mode → on, restart, and confirm after the restart. If the switch isn't there yet, run step 7 once (it fails), and the switch appears.
7. **Install the app:**
   ```sh
   scripts/install-device.sh
   ```
   It builds the Debug app, signs it with your key, installs it and opens it. Run it again whenever the app changes.
   If you're logged in over SSH and signing fails with `errSecInternalComponent`, unlock the keychain first: `security unlock-keychain ~/Library/Keychains/login.keychain-db`.

## First: check that one scan comes back (finishes task 1.1)

1. In Plumb, tap **Accuracy Spike**, type a room name such as `Test`, and tap **Scan test-1**. Walk the room, tap **Done**, and wait for the plan.
2. With the phone plugged in, run `scripts/pull-spike-scans.sh` on the Mac. It should print `import test-1` and the file size.
3. Tell Claude it worked (or paste the error). Claude checks both JSON files and removes the test scan from `Fixtures/scans/` before the real session.

## Each room (do this 5 times)

### Scan it 3 times

1. Set the room up once and leave it that way for all 3 scans: lights on, doors where they usually are.
2. In **Accuracy Spike**, type the room's name. Use the same spelling for all 3 scans; it becomes the scan ID, such as `kitchen-1`.
3. Set **Attempt** to 1, tap **Scan**, walk the room slowly with the phone pointed at the walls, and tap **Done**. Wait for the plan.
4. Tap **Next Attempt** and scan again. Repeat for attempt 3.

The app records scan duration, iOS build, device and the phone's thermal state for you. It deliberately shows no lengths, so the tape readings aren't influenced by the scan.

If a scan goes wrong, scan the same attempt number again: the new one replaces it.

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

**Over the cable (recommended):** plug the phone into the Mac mini and run

```sh
scripts/pull-spike-scans.sh
```

It copies every scan off the phone into `Fixtures/scans/<scan-id>/` and rebuilds `docs/accuracy/spike-1-scans.csv`. Run it as often as you like; a scan already imported is kept unless the phone has a newer one.

**By AirDrop:** open a scan, tap **Share 3 Files**, AirDrop them to a Mac, and then run `scripts/import-spike-scans.py ~/Downloads` (or whichever folder they landed in).

When all 15 scans are imported and the CSV is filled in, tell Claude. It checks that every scan decodes and every CSV row is complete, and commits them.
