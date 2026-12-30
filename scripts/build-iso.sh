#!/usr/bin/env bash
# =====================================================================
#  Build ISO AmbaOS di Arch Linux asli (butuh root & paket archiso).
#  Untuk host non-Arch gunakan scripts/build-iso-docker.sh.
#
#  Pemakaian:  sudo ./scripts/build-iso.sh
#  Variabel:   CALAMARES_COMMIT=<sha>  pin commit AUR calamares (opsional,
#              disarankan untuk build yang dapat direproduksi/diaudit)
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
mkdir -p "$REPO_DIR"
if ! ls "$REPO_DIR"/calamares-[0-9]*.pkg.tar.zst >/dev/null 2>&1; then
    pacman -S --needed --noconfirm base-devel git sudo
    BUILDER="${SUDO_USER:-$(awk -F: '$3>=1000 && $3<60000 {print $1; exit}' /etc/passwd)}"
    if [[ -z "$BUILDER" ]] || ! id "$BUILDER" >/dev/null 2>&1; then
        echo "Tidak ditemukan pengguna biasa untuk membangun paket AUR (makepkg tidak boleh sebagai root)." >&2
        echo "Jalankan sebagai: sudo -u <pengguna-anda> ... atau buat pengguna biasa dulu." >&2
        exit 1
    fi
    TMPB="$(mktemp -d)"
    # Bersihkan direktori sementara juga bila build gagal di tengah jalan.
    trap 'rm -rf "$TMPB"' EXIT
    chown "$BUILDER" "$TMPB"
    # TMPB diteruskan lewat env ke bash -c (bukan interpolasi string),
    # dan commit AUR dicatat agar build bisa diaudit/direproduksi.
    runuser -u "$BUILDER" -- env TMPB="$TMPB" CALAMARES_COMMIT="${CALAMARES_COMMIT:-}" bash -c '
        set -e
        git clone -q https://aur.archlinux.org/calamares.git "$TMPB/calamares"
        if [[ -n "${CALAMARES_COMMIT:-}" ]]; then
            git -C "$TMPB/calamares" checkout -q "$CALAMARES_COMMIT"
        fi
        echo "    calamares AUR commit: $(git -C "$TMPB/calamares" rev-parse HEAD)"
        cd "$TMPB/calamares" && makepkg -s --noconfirm --nocheck
    '
    cp "$TMPB"/calamares/calamares-[0-9]*.pkg.tar.zst "$REPO_DIR/"
    rm -rf "$TMPB"
    trap - EXIT
fi

echo "==> [3/4] Menyiapkan repo lokal di /ambaos-repo..."
# Hanya hapus bila direktori itu benar-benar milik build kita sebelumnya
# (menghindari rm -rf pada path yang berubah isinya secara tak terduga).
if [[ -e /ambaos-repo && ! -d /ambaos-repo ]]; then
    echo "/ambaos-repo ada tetapi bukan direktori - berhenti." >&2
    exit 1
fi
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
