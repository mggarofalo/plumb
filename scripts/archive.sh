#!/usr/bin/env bash
# Archive Plumb with manual App Store signing and export it: upload to App Store Connect, or write an .ipa.
# The caller provides the signing identity (in a keychain codesign can use) and the installed profile:
# scripts/testflight.sh in CI, scripts/archive-local.sh on the Mac mini.
#   CONFIGURATION       Spike (internal TestFlight only) or Release
#   BUILD_NUMBER        CFBundleVersion
#   DEVELOPMENT_TEAM    Team ID
#   PROFILE_NAME        name of the installed IOS_APP_STORE profile for com.mggarofalo.plumb
#   SIGNING_KEYCHAIN    keychain holding the Apple Distribution identity
#   WORK                output folder: Plumb.xcarchive, export/
#   DESTINATION         upload or export
#   ASC_KEY_PATH, ASC_KEY_ID, ASC_ISSUER_ID   App Store Connect API key; needed for upload only
set -euo pipefail
cd "$(dirname "$0")/.."

: "${CONFIGURATION:?}" "${BUILD_NUMBER:?}" "${DEVELOPMENT_TEAM:?}" "${PROFILE_NAME:?}"
: "${SIGNING_KEYCHAIN:?}" "${WORK:?}" "${DESTINATION:?}"

case "$CONFIGURATION" in
  Spike) internal_only=true ;;   # spike code must never reach external testers or the App Store
  Release) internal_only=false ;;
  *) echo "CONFIGURATION must be Spike or Release, got '$CONFIGURATION'" >&2; exit 2 ;;
esac
auth=()
case "$DESTINATION" in
  upload)
    : "${ASC_KEY_PATH:?}" "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}"
    auth=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID") ;;
  export) ;;
  *) echo "DESTINATION must be upload or export, got '$DESTINATION'" >&2; exit 2 ;;
esac

mkdir -p "$WORK"
archive="$WORK/Plumb.xcarchive"
xcodebuild archive \
  -project Plumb.xcodeproj -scheme Plumb -configuration "$CONFIGURATION" \
  -destination 'generic/platform=iOS' -archivePath "$archive" \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  CODE_SIGN_IDENTITY="Apple Distribution" PROVISIONING_PROFILE_SPECIFIER="$PROFILE_NAME" \
  OTHER_CODE_SIGN_FLAGS="--keychain $SIGNING_KEYCHAIN" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER"

cat > "$WORK/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>$DESTINATION</string>
  <key>teamID</key><string>$DEVELOPMENT_TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>provisioningProfiles</key>
  <dict><key>com.mggarofalo.plumb</key><string>$PROFILE_NAME</string></dict>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>testFlightInternalTestingOnly</key><$internal_only/>
  <key>uploadSymbols</key><true/>
</dict>
</plist>
EOF

# Xcode copies with /usr/bin/rsync, which starts its other end as whatever `rsync` comes first on PATH;
# Homebrew's rsync 3.x rejects --extended-attributes and the export fails with "Copy failed".
PATH="/usr/bin:$PATH" xcodebuild -exportArchive \
  -archivePath "$archive" -exportOptionsPlist "$WORK/ExportOptions.plist" -exportPath "$WORK/export" \
  ${auth[@]+"${auth[@]}"}

echo "Exported build $BUILD_NUMBER ($CONFIGURATION, internal-only: $internal_only, destination: $DESTINATION) to $WORK."
