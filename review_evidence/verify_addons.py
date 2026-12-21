"""Read-only verification of the archived addon files against the repo root."""
import hashlib
import json
from pathlib import Path
root = Path(__file__).resolve().parent.parent
manifest = json.loads((root / "review_evidence/addons_sha256.json").read_text(encoding="utf-8"))
failed = []
for relative, expected in manifest.items():
    p = root / relative
    if not p.is_file():
        failed.append((relative, "MISSING"))
    elif hashlib.sha256(p.read_bytes()).hexdigest() != expected:
        failed.append((relative, "DIFFERENT"))
for path, reason in failed:
    print(reason, path)
print(f"{len(manifest)-len(failed)}/{len(manifest)} archived addon files match exactly.")
print("Additional files (such as Godot .uid files) are not part of this check.")
raise SystemExit(bool(failed))
