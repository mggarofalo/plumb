#!/usr/bin/env bash
# Archive Plumb and export a signed App Store .ipa on the Mac mini, from any shell (including a Rex
# agent shell with nobody logged in). Signs with the same Apple Distribution certificate and profile as
# CI, through `build-signing` (agent-skills: skills/build-signing). Doesn't upload.
#
#   scripts/archive-local.sh                       Spike build, number 0.<yyyymmdd>.<hhmm>
#   CONFIGURATION=Release BUILD_NUMBER=0.1 scripts/archive-local.sh
#
# Output: build/archive-local/<build number>/{Plumb.xcarchive,export/Plumb.ipa}. Local build numbers start
# with 0 so they sort below CI's (<run number>.<attempt>) and never block a TestFlight upload.
# Needs: the identity imported once with `build-signing import-identity`, and
# ~/.config/plumb/{signing.env,plumb-appstore.mobileprovision} (kept current by renew-signing.sh).
set -euo pipefail
cd "$(dirname "$0")/.."

conf="$HOME/.config/plumb"
DEVELOPMENT_TEAM="$(sed -n 's/^DEVELOPMENT_TEAM=//p' "$conf/signing.env")"
export DEVELOPMENT_TEAM
export CONFIGURATION="${CONFIGURATION:-Spike}"
export BUILD_NUMBER="${BUILD_NUMBER:-0.$(date +%Y%m%d).$(date +%H%M)}"
PROFILE_NAME="$(build-signing install-profile "$conf/plumb-appstore.mobileprovision")"
SIGNING_KEYCHAIN="$(build-signing keychain)"
export PROFILE_NAME SIGNING_KEYCHAIN
export WORK="$PWD/build/archive-local/$BUILD_NUMBER" DESTINATION=export

exec build-signing run scripts/archive.sh
