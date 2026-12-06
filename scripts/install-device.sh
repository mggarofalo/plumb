#!/usr/bin/env bash
# Build Plumb (Debug) and install and launch it on a connected iPhone.
#
# Signing uses an App Store Connect API key, so no Xcode account sign-in is needed.
# Settings come from the environment, or from ~/.config/plumb/signing.env (never commit it):
#   DEVELOPMENT_TEAM   your 10-character Apple Developer team ID
#   ASC_KEY_ID         the API key's ID
#   ASC_ISSUER_ID      the API key's issuer ID
#   ASC_KEY_PATH       optional; defaults to ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8
#   PLUMB_DEVICE       optional; device UDID or name when more than one iPhone is connected
# See docs/accuracy/spike-1-protocol.md for the one-time setup.
set -euo pipefail
cd "$(dirname "$0")/.."

signing_env="${PLUMB_SIGNING_ENV:-$HOME/.config/plumb/signing.env}"
if [[ -f "$signing_env" ]]; then
    # shellcheck disable=SC1090
    set -a; source "$signing_env"; set +a
fi

missing=()
for name in DEVELOPMENT_TEAM ASC_KEY_ID ASC_ISSUER_ID; do
    [[ -n "${!name:-}" ]] || missing+=("$name")
done
if (( ${#missing[@]} )); then
    echo "Missing ${missing[*]}. Set them in the environment or in $signing_env." >&2
    exit 1
fi
key_path="${ASC_KEY_PATH:-$HOME/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8}"
if [[ ! -f "$key_path" ]]; then
    echo "API key not found at $key_path (set ASC_KEY_PATH)." >&2
    exit 1
fi

devices_json="$(mktemp)"
trap 'rm -f "$devices_json"' EXIT
xcrun devicectl list devices --quiet --json-output "$devices_json" >/dev/null
device="$(python3 - "$devices_json" "${PLUMB_DEVICE:-}" <<'EOF'
import json, sys
devices = json.load(open(sys.argv[1]))["result"]["devices"]
wanted = sys.argv[2]
phones = [
    d for d in devices
    if d["hardwareProperties"].get("reality") == "physical"
    and d["hardwareProperties"].get("deviceType") == "iPhone"
]
if wanted:
    phones = [d for d in phones if wanted in (d["hardwareProperties"].get("udid"), d["deviceProperties"].get("name"))]
if not phones:
    sys.exit("No iPhone found. Connect it by USB, unlock it and tap Trust; then run `xcrun devicectl list devices`.")
if len(phones) > 1:
    names = ", ".join(f'{d["deviceProperties"]["name"]} ({d["hardwareProperties"]["udid"]})' for d in phones)
    sys.exit(f"More than one iPhone: {names}. Set PLUMB_DEVICE.")
d = phones[0]
print(d["hardwareProperties"]["udid"], d["deviceProperties"]["name"], sep="\t")
EOF
)"
udid="${device%%$'\t'*}"
echo "Installing on ${device#*$'\t'} ($udid)"

derived_data="build/device"
xcodebuild build \
    -project Plumb.xcodeproj \
    -scheme Plumb \
    -configuration Debug \
    -destination "platform=iOS,id=$udid" \
    -derivedDataPath "$derived_data" \
    -allowProvisioningUpdates \
    -allowProvisioningDeviceRegistration \
    -authenticationKeyPath "$key_path" \
    -authenticationKeyID "$ASC_KEY_ID" \
    -authenticationKeyIssuerID "$ASC_ISSUER_ID" \
    DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
    -quiet

app="$derived_data/Build/Products/Debug-iphoneos/Plumb.app"
xcrun devicectl device install app --device "$udid" "$app"
xcrun devicectl device process launch --device "$udid" com.mggarofalo.plumb
echo "Plumb is running on the phone. Open Accuracy Spike."
