#!/usr/bin/env bash
# Build and test Plumb on an iPhone simulator. CI runs exactly this script.
# Override the simulator with PLUMB_SIMULATOR_ID=<udid>.
set -euo pipefail
cd "$(dirname "$0")/.."

simulator_id="${PLUMB_SIMULATOR_ID:-$(
    xcrun simctl list devices available --json |
        python3 -c '
import json, re, sys
devices = json.load(sys.stdin)["devices"]
def version(runtime):
    m = re.search(r"\.SimRuntime\.iOS-(\d+)-(\d+)$", runtime)
    return (int(m[1]), int(m[2])) if m else None
ios = sorted((r for r in devices if version(r)), key=version, reverse=True)
for runtime in ios:
    for d in devices[runtime]:
        if d["name"].startswith("iPhone"):
            print(d["udid"]); sys.exit()
sys.exit("no available iPhone simulator")
'
)}"
echo "Using simulator $simulator_id"

xcodebuild test \
    -project Plumb.xcodeproj \
    -scheme Plumb \
    -destination "platform=iOS Simulator,id=$simulator_id" \
    -quiet
