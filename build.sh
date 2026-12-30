#!/usr/bin/env bash
set -e
REPO="/home/yura/dedal/put_repo"
CACHE="/home/yura/dedal/put_cache"
OUT="/home/yura/dedal/put_router_v2.1.zip"

python3 - "$REPO" "$CACHE" "$OUT" << 'PY'
import os, sys, zipfile

repo, cache, out = sys.argv[1], sys.argv[2], sys.argv[3]
include_repo = ["META-INF", "customize.sh", "action.sh", "module.prop", "service.sh", "uninstall.sh", "scripts", "profile"]

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as zf:
    for item in include_repo:
        full = os.path.join(repo, item)
        if os.path.isfile(full):
            zf.write(full, item)
        elif os.path.isdir(full):
            for root, _, files in os.walk(full):
                for f in files:
                    p = os.path.join(root, f)
                    zf.write(p, os.path.relpath(p, repo))
    for root, _, files in os.walk(cache):
        for f in files:
            p = os.path.join(root, f)
            zf.write(p, os.path.relpath(p, cache))

print(f"BUILT_OK: {out} ({os.path.getsize(out) // 1024 // 1024} MB)")
PY
