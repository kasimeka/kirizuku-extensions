#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
rm -rf dist
mkdir -p dist

python3 - <<'PY'
import pathlib, re, zipfile

root = pathlib.Path("extensions")
lib_root = pathlib.Path("lib")
dist = pathlib.Path("dist")
req_re = re.compile(r"""require\s*\(\s*["']lib\.([a-zA-Z0-9_./-]+)["']\s*\)""")

for mod_dir in sorted(p for p in root.iterdir() if p.is_dir() and not p.name.startswith("_")):
    out_zip = dist / f"{mod_dir.name}.kiri"
    referenced_libs = set()
    for lua_file in mod_dir.rglob("*.lua"):
        text = lua_file.read_text(encoding="utf-8")
        for match in req_re.findall(text):
            referenced_libs.add(match.replace(".", "/") + ".lua")
    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for file_path in sorted(
            p for p in mod_dir.rglob("*") if p.is_file() and p.name != "test.lua" and not p.name.endswith("_test.lua")
        ):
            zf.write(file_path, file_path.relative_to(mod_dir).as_posix())
        for rel in sorted(referenced_libs):
            lib_path = lib_root / rel
            if not lib_path.is_file():
                raise FileNotFoundError(f"{mod_dir.name}: missing shared lib {lib_path}")
            zf.write(lib_path, f"lib/{rel}")
    libs_note = f" + libs={sorted(referenced_libs)}" if referenced_libs else ""
    print(f"wrote {out_zip} ({out_zip.stat().st_size} bytes){libs_note}")
PY
