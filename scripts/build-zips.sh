#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
rm -rf dist
mkdir -p dist

python3 - <<'PY'
import pathlib, zipfile

root = pathlib.Path("extensions")
dist = pathlib.Path("dist")
for mod_dir in sorted(p for p in root.iterdir() if p.is_dir() and not p.name.startswith("_")):
    out_zip = dist / f"{mod_dir.name}.zip"
    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for file_path in sorted(p for p in mod_dir.rglob("*") if p.is_file()):
            zf.write(file_path, file_path.relative_to(mod_dir).as_posix())
    print(f"wrote {out_zip} ({out_zip.stat().st_size} bytes)")
PY
