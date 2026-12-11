#!/usr/bin/env bash
# Renew the Apple Distribution certificate and App Store profile that the
# TestFlight workflow signs with, and rotate the GitHub secrets that hold them.
#
#   scripts/renew-signing.sh [--dry-run] [--force] [--days N]
#
# Does nothing unless the current certificate or profile expires within N days
# (default 45, so a monthly schedule always gets at least one run in the window).
# When due it:
#   1. makes a new private key + CSR, a DISTRIBUTION certificate and a profile
#      named "Plumb App Store CI <date>" through the App Store Connect API;
#   2. checks locally that key, certificate and profile belong together;
#   3. replaces DIST_CERT_P12_BASE64, DIST_CERT_PASSWORD and PROFILE_BASE64;
#   4. runs the TestFlight workflow on main and waits for it to pass;
#   5. only then revokes the old certificate and deletes the old profile.
# If step 4 fails, the old secrets are put back and nothing is revoked.
# It opens a GitHub issue after a renewal and on any failure.
#
# Reads ~/.config/plumb/signing.env (ASC_KEY_ID, ASC_ISSUER_ID) and the Admin
# API key ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8. Signing
# material lives in ~/.config/plumb (mode 600); nothing secret is printed.
# Scheduled by scripts/launchd/com.mggarofalo.plumb-signing-renew.plist.
set -Eeuo pipefail

REPO=mggarofalo/plumb
BUNDLE_ID=com.mggarofalo.plumb
PROFILE_PREFIX="Plumb App Store CI"
CONF="$HOME/.config/plumb"
OPENSSL=/usr/bin/openssl   # LibreSSL: its PKCS#12 output imports with macOS `security`
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"

dry_run=false force=false days=45
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) dry_run=true ;;
        --force) force=true ;;
        --days) days="$2"; shift ;;
        -h|--help) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
    shift
done

log() { printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$*"; }
asc() { python3 -I "$SCRIPTS/asc.py" "$@"; }
logfile="$(mktemp -t plumb-renew)"
exec > >(tee -a "$logfile") 2>&1

open_issue() {  # title, body
    $dry_run && { log "dry run: would open issue '$1'"; return; }
    gh issue create -R "$REPO" --title "$1" --body "$2" >/dev/null && log "opened issue: $1" ||
        log "could not open issue: $1"
}

on_error() {
    local rc=$? line=$1
    trap - ERR
    log "FAILED at line $line (exit $rc)"
    open_issue "Signing renewal failed ($(date +%Y-%m-%d))" "$(printf 'scripts/renew-signing.sh failed on %s at line %s (exit %s).\n\nThe old certificate has not been revoked.%s\n\nLog tail:\n```\n%s\n```' \
        "$(hostname -s)" "$line" "$rc" "${rollback_note:-}" "$(tail -40 "$logfile")")"
    exit "$rc"
}
trap 'on_error $LINENO' ERR

days_until() { python3 -I -c 'import sys,datetime as d; e=d.datetime.fromisoformat(sys.argv[1]); print((e-d.datetime.now(d.timezone.utc)).days)' "$1"; }

# --- current state -----------------------------------------------------------
bundle_id_res="$(asc GET "/v1/bundleIds?filter[identifier]=$BUNDLE_ID" |
    jq -r --arg b "$BUNDLE_ID" '.data[] | select(.attributes.identifier == $b) | .id')"
[ -n "$bundle_id_res" ] || { log "bundle ID $BUNDLE_ID is not registered"; false; }

profiles="$(asc GET "/v1/bundleIds/$bundle_id_res/profiles?limit=200")"
current="$(jq -c --arg p "$PROFILE_PREFIX" '
    [.data[] | select(.attributes.profileType == "IOS_APP_STORE" and .attributes.profileState == "ACTIVE"
                      and (.attributes.name | startswith($p)))]
    | sort_by(.attributes.expirationDate) | last // empty' <<<"$profiles")"

if [ -n "$current" ]; then
    old_profile_id="$(jq -r .id <<<"$current")"
    old_profile_name="$(jq -r .attributes.name <<<"$current")"
    old_certs="$(asc GET "/v1/profiles/$old_profile_id/certificates" | jq -c '[.data[] | {id, exp: .attributes.expirationDate}]')"
    expiry="$(jq -r --arg p "$(jq -r .attributes.expirationDate <<<"$current")" '[.[].exp, $p] | min' <<<"$old_certs")"
    left="$(days_until "$expiry")"
    log "current profile '$old_profile_name' ($old_profile_id), certificates $(jq -r '[.[].id] | join(",")' <<<"$old_certs"); earliest expiry $expiry ($left days)"
else
    old_profile_id="" old_certs="[]" left=-1
    log "no active '$PROFILE_PREFIX' profile found"
fi

if ! $force && [ "$left" -gt "$days" ]; then
    log "not due: $left days left, renewing at $days. Nothing to do."
    exit 0
fi
if $dry_run; then
    log "dry run: would create a DISTRIBUTION certificate and profile '$PROFILE_PREFIX $(date +%Y-%m-%d)', rotate 3 secrets, run TestFlight on main, then revoke $(jq -r '[.[].id] | join(",")' <<<"$old_certs") and delete profile ${old_profile_id:-none}"
    exit 0
fi

# --- new material ------------------------------------------------------------
umask 077
stamp="$(date +%Y%m%d-%H%M%S)"
work="$CONF/renew-$stamp"
mkdir -p "$work"
log "working in $work"

$OPENSSL genrsa -out "$work/dist.key" 2048 2>/dev/null
$OPENSSL req -new -key "$work/dist.key" -subj "/CN=Plumb CI Distribution/C=US" -out "$work/dist.csr"
csr="$(grep -v -- ----- "$work/dist.csr" | tr -d '\n')"
asc POST /v1/certificates "$(jq -nc --arg c "$csr" '{data:{type:"certificates",attributes:{certificateType:"DISTRIBUTION",csrContent:$c}}}')" > "$work/dist.json"
new_cert_id="$(jq -r .data.id "$work/dist.json")"
log "created certificate $new_cert_id, expires $(jq -r .data.attributes.expirationDate "$work/dist.json")"
jq -r .data.attributes.certificateContent "$work/dist.json" | base64 --decode > "$work/dist.cer"
$OPENSSL x509 -inform DER -in "$work/dist.cer" -out "$work/dist.pem"
$OPENSSL rand -hex 16 > "$work/dist.p12.pass"
$OPENSSL pkcs12 -export -inkey "$work/dist.key" -in "$work/dist.pem" -name "Plumb CI Distribution" \
    -out "$work/dist.p12" -passout "file:$work/dist.p12.pass"

new_profile_name="$PROFILE_PREFIX $(date +%Y-%m-%d)"
asc POST /v1/profiles "$(jq -nc --arg n "$new_profile_name" --arg b "$bundle_id_res" --arg c "$new_cert_id" \
    '{data:{type:"profiles",attributes:{name:$n,profileType:"IOS_APP_STORE"},relationships:{bundleId:{data:{type:"bundleIds",id:$b}},certificates:{data:[{type:"certificates",id:$c}]}}}}')" > "$work/profile.json"
new_profile_id="$(jq -r .data.id "$work/profile.json")"
log "created profile '$new_profile_name' ($new_profile_id)"
jq -r .data.attributes.profileContent "$work/profile.json" | base64 --decode > "$work/plumb-appstore.mobileprovision"

# --- local checks ------------------------------------------------------------
[ "$($OPENSSL x509 -in "$work/dist.pem" -noout -pubkey)" = "$($OPENSSL pkey -in "$work/dist.key" -pubout)" ] ||
    { log "certificate does not match the new private key"; false; }
$OPENSSL smime -verify -noverify -inform DER -in "$work/plumb-appstore.mobileprovision" -out "$work/profile.plist" 2>/dev/null
python3 -I -c 'import plistlib,sys; p=plistlib.load(open(sys.argv[1],"rb")); sys.exit(open(sys.argv[2],"rb").read() not in p["DeveloperCertificates"])' "$work/profile.plist" "$work/dist.cer" ||
    { log "profile does not embed the new certificate"; false; }
grep -q "$BUNDLE_ID" "$work/profile.plist" || { log "profile is not for $BUNDLE_ID"; false; }
$OPENSSL pkcs12 -in "$work/dist.p12" -nokeys -passin "file:$work/dist.p12.pass" >/dev/null 2>&1 ||
    { log "cannot read back the .p12"; false; }
log "local checks passed"

# --- rotate secrets ------------------------------------------------------------
set_secrets() {  # dir holding dist.p12, dist.p12.pass, plumb-appstore.mobileprovision
    base64 -i "$1/dist.p12" | gh secret set DIST_CERT_P12_BASE64 -R "$REPO"
    gh secret set DIST_CERT_PASSWORD -R "$REPO" < "$1/dist.p12.pass"
    base64 -i "$1/plumb-appstore.mobileprovision" | gh secret set PROFILE_BASE64 -R "$REPO"
}
set_secrets "$work"
log "rotated DIST_CERT_P12_BASE64, DIST_CERT_PASSWORD, PROFILE_BASE64"

# --- prove it in CI ------------------------------------------------------------
started="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
gh workflow run testflight.yml -R "$REPO" --ref main
run_id=""
for _ in $(seq 1 30); do
    sleep 10
    run_id="$(gh run list -R "$REPO" -w testflight.yml -e workflow_dispatch -L 5 --json databaseId,createdAt |
        jq -r --arg s "$started" '[.[] | select(.createdAt >= $s)] | last | .databaseId // empty')"
    [ -n "$run_id" ] && break
done
[ -n "$run_id" ] || { log "TestFlight run did not start"; false; }
log "waiting for TestFlight run https://github.com/$REPO/actions/runs/$run_id"
if ! gh run watch "$run_id" -R "$REPO" --exit-status >/dev/null 2>&1; then
    if [ -s "$CONF/dist.p12" ]; then
        set_secrets "$CONF"
        rollback_note=" The TestFlight run with the new material failed (https://github.com/$REPO/actions/runs/$run_id), so the old secrets were restored. The new certificate $new_cert_id and profile $new_profile_id are unused; revoke them or retry with --force."
    fi
    log "TestFlight run $run_id failed"
    false
fi
log "TestFlight run $run_id passed with the new material"

# --- retire the old material -------------------------------------------------
for id in $(jq -r '.[].id' <<<"$old_certs"); do
    [ "$id" = "$new_cert_id" ] && continue
    asc DELETE "/v1/certificates/$id" >/dev/null && log "revoked old certificate $id"
done
if [ -n "$old_profile_id" ]; then
    asc DELETE "/v1/profiles/$old_profile_id" >/dev/null 2>&1 && log "deleted old profile $old_profile_id" ||
        log "old profile $old_profile_id already gone (revoking its certificate invalidates it)"
fi
mkdir -p "$work/previous"
for f in dist.key dist.csr dist.json dist.cer dist.pem dist.p12 dist.p12.pass plumb-appstore.mobileprovision profile.json; do
    [ -e "$CONF/$f" ] && mv "$CONF/$f" "$work/previous/"
    [ -e "$work/$f" ] && cp -p "$work/$f" "$CONF/$f"
done

# Local signing (scripts/archive-local.sh) uses the build-signing keychain; give it the new identity.
build_signing="$HOME/.local/bin/build-signing"
if [ -x "$build_signing" ]; then
    if "$build_signing" import-identity "$CONF/dist.p12" "$CONF/dist.p12.pass" >/dev/null; then
        log "imported the new identity into $("$build_signing" keychain)"
    else
        log "could not import the new identity for local signing; run build-signing import-identity by hand"
    fi
fi

expires="$(jq -r .data.attributes.expirationDate "$work/profile.json")"
log "renewed: certificate $new_cert_id, profile '$new_profile_name', expires $expires"
open_issue "Signing renewed; next expiry $(cut -c1-10 <<<"$expires")" "$(printf 'scripts/renew-signing.sh on %s renewed TestFlight signing.\n\n- Certificate %s, profile %s (%s), expires %s\n- Verified by https://github.com/%s/actions/runs/%s\n- Old certificate(s) %s revoked\n\nNothing to do; close this issue.' \
    "$(hostname -s)" "$new_cert_id" "$new_profile_name" "$new_profile_id" "$expires" "$REPO" "$run_id" "$(jq -r '[.[].id] | join(", ")' <<<"$old_certs")")"
