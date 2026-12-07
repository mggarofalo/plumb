#!/usr/bin/env python3
"""Import accuracy-spike exports into Fixtures/scans/<scan-id>/.

Usage: scripts/import-spike-scans.py SOURCE [SOURCE ...]

Each SOURCE is a file or a folder searched recursively: a folder `tailscale file get`
emptied the Taildrop inbox into, an iCloud Drive folder, or ~/Downloads after an AirDrop.
The app names its files <scan-id>.capturedRoomData.json (or .plist, when only the property
list encoder could encode the raw data), <scan-id>.capturedRoom.json, <scan-id>.meta.json and
<scan-id>.export-log.txt; they land as Fixtures/scans/<scan-id>/capturedRoomData.json and
so on. A scan whose raw data couldn't be encoded is imported without it. A scan that is already imported is replaced when the new copy started later.

Afterwards docs/accuracy/spike-1-scans.csv is rebuilt from every imported meta.json,
so scan duration, iOS build and thermal state never need typing.
"""
import csv
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURES = ROOT / "Fixtures" / "scans"
SCANS_CSV = ROOT / "docs" / "accuracy" / "spike-1-scans.csv"
# Finder renames a repeated download "kitchen-1.meta 2.json"; the " 2" marks a separate export.
NAME = re.compile(
    r"^(?P<scan>[a-z0-9]+(?:-[a-z0-9]+)*-\d+)\."
    r"(?P<kind>capturedRoomData|capturedRoom|meta|export-log)(?P<copy> \d+)?\.(?P<ext>json|plist|txt)$"
)


def collect(sources):
    """scan id -> {kind: path} for the latest export of each scan found under the sources.

    Files belong to one export when they share a folder, scan id and Finder copy suffix.
    When a scan was exported more than once, the export whose meta.json started last wins.
    """
    exports = {}
    for source in map(Path, sources):
        files = [source] if source.is_file() else sorted(p for p in source.rglob("*") if p.is_file())
        for path in files:
            match = NAME.match(path.name)
            if match:
                key = (match["scan"], path.parent, match["copy"] or "")
                exports.setdefault(key, {})[match["kind"] + "." + match["ext"]] = path
    scans = {}
    for (scan_id, _, _), files in exports.items():
        current = scans.get(scan_id)
        if current is None or export_started(files) > export_started(current):
            scans[scan_id] = files
    return scans


def export_started(files):
    return started_at(files["meta.json"]) if "meta.json" in files else ""


def started_at(meta_path):
    return json.loads(meta_path.read_text())["startedAt"]


def import_scan(scan_id, files):
    if "meta.json" not in files:
        print(f"skip {scan_id}: needs at least meta.json, found {sorted(files)}")
        return False
    target = FIXTURES / scan_id
    existing = target / "meta.json"
    if existing.exists():
        if started_at(existing) >= started_at(files["meta.json"]):
            print(f"keep {scan_id}: the imported copy is the same scan or newer")
            return False
        shutil.rmtree(target)
        print(f"replace {scan_id} with a later scan")
    target.mkdir(parents=True)
    for kind, path in files.items():
        shutil.copyfile(path, target / kind)
    size = sum(p.stat().st_size for p in target.iterdir()) / 1_000_000
    missing = "" if "capturedRoom.json" in files else " (no capturedRoom.json: processing failed)"
    if not {"capturedRoomData.json", "capturedRoomData.plist"} & set(files):
        missing += " (no raw data: it couldn't be encoded, see export-log.txt)"
    print(f"import {scan_id}: {size:.1f} MB{missing}")
    return True


def write_scans_csv():
    rows = []
    for meta_path in sorted(FIXTURES.glob("*/meta.json")):
        meta = json.loads(meta_path.read_text())
        labels = meta.get("labels", {})
        count = lambda prefix: sum(1 for label in labels if re.fullmatch(prefix + r"\d+", label))
        build = re.search(r"Build (\w+)", meta["osVersion"])
        rows.append({
            "scan_id": meta_path.parent.name,
            "room": meta_path.parent.name.rsplit("-", 1)[0],
            "attempt": meta["attempt"],
            "started_at": meta["startedAt"],
            "duration_s": round(meta["durationSeconds"], 1),
            "ios_version": meta["osVersion"],
            "ios_build": build[1] if build else "",
            "device_model": meta["deviceModel"],
            "max_thermal_state": meta["maxThermalState"],
            "walls": count("W"),
            "doors": count("D"),
            "windows": count("Win"),
            "openings": count("O"),
            "processed": (meta_path.parent / "capturedRoom.json").exists(),
            "processing_error": meta.get("processingError") or "",
        })
    SCANS_CSV.parent.mkdir(parents=True, exist_ok=True)
    with SCANS_CSV.open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]) if rows else ["scan_id"], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print(f"{SCANS_CSV.relative_to(ROOT)}: {len(rows)} scans")


def main(argv):
    if not argv:
        sys.exit(__doc__)
    scans = collect(argv)
    if not scans:
        sys.exit("No spike export files found (expected names like kitchen-1.meta.json).")
    for scan_id in sorted(scans):
        import_scan(scan_id, scans[scan_id])
    write_scans_csv()


if __name__ == "__main__":
    main(sys.argv[1:])
