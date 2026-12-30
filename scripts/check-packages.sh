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

# Abaikan komentar & baris kosong SETELAH di-strip: versi lama memeriksa
# baris mentah, sehingga komentar ber-indent ("  # catatan") ikut terbaca
# sebagai nama paket dan dilaporkan "tidak ditemukan".
pkgs = []
for line in open(pkg_file):
    stripped = line.strip()
    if stripped and not stripped.startswith("#"):
        pkgs.append(stripped.split()[0])

missing, groups, ok = [], [], 0

def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "ambaos-check-packages/2.0"})
    with urllib.request.urlopen(req, timeout=25) as r:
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
