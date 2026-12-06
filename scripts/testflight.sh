#!/usr/bin/env bash
# Archive Plumb, sign it for the App Store, and upload it to TestFlight.
#
# Runs in CI (.github/workflows/testflight.yml). Signing material comes from the
# environment, never from the login keychain:
#   ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8      App Store Connect API key (Admin role)
#   DIST_CERT_P12_BASE64, DIST_CERT_PASSWORD   Apple Distribution certificate + private key
#   PROFILE_BASE64                             IOS_APP_STORE provisioning profile for com.mggarofalo.plumb
#   DEVELOPMENT_TEAM                           Team ID
#   BUILD_NUMBER                               CFBundleVersion; must increase with every upload
#   CONFIGURATION                              Spike (internal TestFlight only) or Release
set -euo pipefail

: "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}" "${ASC_KEY_P8:?}"
: "${DIST_CERT_P12_BASE64:?}" "${DIST_CERT_PASSWORD:?}" "${PROFILE_BASE64:?}"
: "${DEVELOPMENT_TEAM:?}" "${BUILD_NUMBER:?}" "${CONFIGURATION:?}"

case "$CONFIGURATION" in
  Spike) internal_only=true ;;   # spike code must never reach external testers or the App Store
  Release) internal_only=false ;;
  *) echo "CONFIGURATION must be Spike or Release, got '$CONFIGURATION'" >&2; exit 2 ;;
esac

work="${RUNNER_TEMP:-$(mktemp -d)}/testflight"
rm -rf "$work" && mkdir -p "$work"
keychain="$work/signing.keychain-db"
keychain_password="$(openssl rand -hex 24)"

cleanup() { security delete-keychain "$keychain" 2>/dev/null || true; rm -rf "$work"; }
trap cleanup EXIT

# Distribution identity in a throwaway keychain.
echo "$DIST_CERT_P12_BASE64" | base64 --decode > "$work/dist.p12"
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 3600 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$work/dist.p12" -k "$keychain" -P "$DIST_CERT_PASSWORD" -f pkcs12 -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple: -s -k "$keychain_password" "$keychain" >/dev/null
security list-keychains -d user -s "$keychain" $(security list-keychains -d user | tr -d '"')

# Provisioning profile where Xcode looks for it.
echo "$PROFILE_BASE64" | base64 --decode > "$work/profile.mobileprovision"
security cms -D -i "$work/profile.mobileprovision" > "$work/profile.plist"
profile_uuid="$(/usr/libexec/PlistBuddy -c 'Print :UUID' "$work/profile.plist")"
profile_name="$(/usr/libexec/PlistBuddy -c 'Print :Name' "$work/profile.plist")"
for dir in "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" "$HOME/Library/MobileDevice/Provisioning Profiles"; do
  mkdir -p "$dir" && cp "$work/profile.mobileprovision" "$dir/$profile_uuid.mobileprovision"
done

key_path="$work/AuthKey_$ASC_KEY_ID.p8"
printf '%s\n' "$ASC_KEY_P8" > "$key_path"

archive="$work/Plumb.xcarchive"
xcodebuild archive \
  -project Plumb.xcodeproj -scheme Plumb -configuration "$CONFIGURATION" \
  -destination 'generic/platform=iOS' -archivePath "$archive" \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
  CODE_SIGN_IDENTITY="Apple Distribution" PROVISIONING_PROFILE_SPECIFIER="$profile_name" \
  OTHER_CODE_SIGN_FLAGS="--keychain $keychain" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER"

cat > "$work/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>$DEVELOPMENT_TEAM</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>provisioningProfiles</key>
  <dict><key>com.mggarofalo.plumb</key><string>$profile_name</string></dict>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>testFlightInternalTestingOnly</key><$internal_only/>
  <key>uploadSymbols</key><true/>
</dict>
</plist>
EOF

xcodebuild -exportArchive \
  -archivePath "$archive" -exportOptionsPlist "$work/ExportOptions.plist" -exportPath "$work/export" \
  -authenticationKeyPath "$key_path" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"

echo "Uploaded build $BUILD_NUMBER ($CONFIGURATION, internal-only: $internal_only) to App Store Connect."
