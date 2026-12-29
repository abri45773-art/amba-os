#!/usr/bin/env bash
# =====================================================================
#  Build ISO AmbaOS di Arch Linux asli (butuh root & paket archiso).
#  Untuk host non-Arch gunakan scripts/build-iso-docker.sh.
#
#  Pemakaian:  sudo ./scripts/build-iso.sh
# =====================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="${WORK_DIR:-/tmp/ambaos-build/work}"
OUT_DIR="${OUT_DIR:-${ROOT_DIR}/out}"
REPO_DIR="${ROOT_DIR}/repo"

# Sinkronkan panduan HTML ke dalam ISO (agar selalu versi terbaru)
mkdir -p "$ROOT_DIR/iso/airootfs/usr/share/ambaos"
cp -f "$ROOT_DIR/docs/panduan.html" "$ROOT_DIR/iso/airootfs/usr/share/ambaos/panduan.html"

if [[ $EUID -ne 0 ]]; then
    echo "Jalankan dengan sudo: sudo $0" >&2
    exit 1
fi

echo "==> [1/4] Memasang archiso..."
pacman -S --needed --noconfirm archiso

echo "==> [2/4] Menyiapkan paket calamares (AUR) bila belum ada..."
if ! ls "$REPO_DIR"/calamares-[0-9]*.pkg.tar.zst >/dev/null 2>&1; then
    pacman -S --needed --noconfirm base-devel git sudo
    BUILDER="${SUDO_USER:-$(awk -F: '$3>=1000 && $3<60000 {print $1; exit}' /etc/passwd)}"
    TMPB="$(mktemp -d)"
    chown "$BUILDER" "$TMPB"
    runuser -u "$BUILDER" -- bash -c \
        "git clone -q https://aur.archlinux.org/calamares.git '$TMPB/calamares' && cd '$TMPB/calamares' && makepkg -s --noconfirm --nocheck"
    cp "$TMPB"/calamares/calamares-[0-9]*.pkg.tar.zst "$REPO_DIR/"
    rm -rf "$TMPB"
fi

echo "==> [3/4] Menyiapkan repo lokal di /ambaos-repo..."
rm -rf /ambaos-repo
mkdir -p /ambaos-repo
cp -a "$REPO_DIR"/calamares-[0-9]*.pkg.tar.zst /ambaos-repo/
repo-add /ambaos-repo/ambaos-local.db.tar.gz /ambaos-repo/calamares-[0-9]*.pkg.tar.zst

echo "==> [4/4] mkarchiso..."
mkdir -p "$WORK_DIR" "$OUT_DIR"
mkarchiso -v -w "$WORK_DIR" -o "$OUT_DIR" "$ROOT_DIR/iso"

echo
echo "==> Selesai. ISO ada di:"
ls -lh "$OUT_DIR"/*.iso
