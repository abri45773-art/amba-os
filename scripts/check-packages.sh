#!/usr/bin/env bash
# =====================================================================
#  Cek semua nama paket di iso/packages.x86_64 ke API resmi Arch Linux.
#  Paket lokal (dibangun sendiri) dilewati.
# =====================================================================
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_FILE="$ROOT_DIR/iso/packages.x86_64"
LOCAL_PKGS=("calamares")   # paket yang di-build dari AUR, bukan dari repo resmi

python3 - "$PKG_FILE" "${LOCAL_PKGS[@]}" <<'PY'
import json, sys, urllib.parse, urllib.request

pkg_file, *local = sys.argv[1:]
pkgs = [l.strip() for l in open(pkg_file) if l.strip() and not l.startswith("#")]
missing, groups, ok = [], [], 0

def get(url):
    with urllib.request.urlopen(url, timeout=25) as r:
        return json.load(r)

for p in pkgs:
    if p in local:
        print(f"  [lokal] {p}")
        continue
    try:
        res = get("https://archlinux.org/packages/search/json/?name=" + urllib.parse.quote(p)).get("results", [])
        if res:
            ok += 1
            continue
        grp = get("https://archlinux.org/groups/search/json/?name=" + urllib.parse.quote(p)).get("results", [])
        if grp:
            groups.append(p)
        else:
            missing.append(p)
    except Exception as e:
        missing.append(f"{p} (error: {e})")

print(f"\nOK: {ok} paket | grup: {groups or '-'}")
print("TIDAK DITEMUKAN:", missing or "tidak ada")
sys.exit(1 if missing else 0)
PY
