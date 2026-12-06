#!/usr/bin/env python3
"""Minimal App Store Connect API client: asc.py METHOD PATH [JSON_BODY]

Prints the response body (or {"status": N} for an empty one) and exits 1 on an
HTTP error, printing Apple's error body to stderr. Standard library plus the
`openssl` CLI only, so it runs under launchd without extra Python packages.

Credentials: ASC_KEY_ID and ASC_ISSUER_ID from the environment or
~/.config/plumb/signing.env; the key from ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8.
"""
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

API = "https://api.appstoreconnect.apple.com"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(der: bytes) -> bytes:
    """ECDSA DER signature (SEQUENCE of two INTEGERs) -> 64-byte r||s for ES256."""
    assert der[0] == 0x30
    i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    out = b""
    for _ in range(2):
        assert der[i] == 0x02
        n = der[i + 1]
        out += der[i + 2 : i + 2 + n].lstrip(b"\x00").rjust(32, b"\x00")
        i += 2 + n
    return out


def credentials() -> tuple[str, str, str]:
    env = {}
    path = os.path.expanduser("~/.config/plumb/signing.env")
    if os.path.exists(path):
        for line in open(path):
            if "=" in line and not line.lstrip().startswith("#"):
                k, v = line.strip().split("=", 1)
                env[k] = v
    kid = os.environ.get("ASC_KEY_ID") or env["ASC_KEY_ID"]
    iss = os.environ.get("ASC_ISSUER_ID") or env["ASC_ISSUER_ID"]
    return kid, iss, os.path.expanduser(f"~/.appstoreconnect/private_keys/AuthKey_{kid}.p8")


def token() -> str:
    kid, iss, key_path = credentials()
    now = int(time.time())
    header = b64url(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}).encode())
    claims = b64url(json.dumps({"iss": iss, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}).encode())
    signing_input = f"{header}.{claims}".encode()
    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path],
        input=signing_input, capture_output=True, check=True,
    ).stdout
    return f"{header}.{claims}.{b64url(der_to_raw(der))}"


def main() -> int:
    method, path = sys.argv[1], sys.argv[2]
    body = sys.argv[3].encode() if len(sys.argv) > 3 else None
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(
        url, data=body, method=method,
        headers={"Authorization": f"Bearer {token()}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as resp:
            out = resp.read()
            print(out.decode() if out else json.dumps({"status": resp.status}))
    except urllib.error.HTTPError as e:
        print(e.read().decode(), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
