#!/usr/bin/env bash
# Copy every accuracy-spike scan off the connected iPhone over USB and import it
# into Fixtures/scans/ (see scripts/import-spike-scans.py).
# Set PLUMB_DEVICE to a device UDID or name when more than one iPhone is connected.
set -euo pipefail
cd "$(dirname "$0")/.."

device="${PLUMB_DEVICE:-}"
if [[ -z "$device" ]]; then
    devices_json="$(mktemp)"
    xcrun devicectl list devices --quiet --json-output "$devices_json" >/dev/null
    device="$(python3 -c '
import json, sys
phones = [d["hardwareProperties"]["udid"] for d in json.load(open(sys.argv[1]))["result"]["devices"]
          if d["hardwareProperties"].get("reality") == "physical" and d["hardwareProperties"].get("deviceType") == "iPhone"]
if len(phones) != 1:
    sys.exit(f"Found {len(phones)} iPhones; connect one or set PLUMB_DEVICE.")
print(phones[0])
' "$devices_json")"
    rm -f "$devices_json"
fi

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
xcrun devicectl device copy from \
    --device "$device" \
    --domain-type appDataContainer \
    --domain-identifier com.mggarofalo.plumb \
    --source Documents/SpikeScans \
    --destination "$staging/SpikeScans"
python3 scripts/import-spike-scans.py "$staging/SpikeScans"
