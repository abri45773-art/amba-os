#!/usr/bin/env bash
# =====================================================================
#  Build ISO AmbaOS memakai Docker - host TIDAK perlu Arch Linux.
#  Syarat: Docker terpasang dan bisa menjalankan container privileged.
#
#  Pemakaian:  ./scripts/build-iso-docker.sh
#  Variabel:   OUT_DIR=... WORK_DIR=... ARCH_IMAGE=archlinux:latest
#              CALAMARES_COMMIT=<sha>  pin commit AUR calamares (opsional)
#  Keamanan:   untuk build yang dapat direproduksi, pin ARCH_IMAGE ke
#              digest, mis. ARCH_IMAGE=archlinux@sha256:<digest>.
#              Tag "latest" bergerak mengikuti rilis Arch terbaru.
# =====================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${ARCH_IMAGE:-archlinux:latest}"
WORK_DIR="${WORK_DIR:-/tmp/ambaos-build/work}"
OUT_DIR="${OUT_DIR:-${ROOT_DIR}/out}"
REPO_DIR="${ROOT_DIR}/repo"

# Sinkronkan panduan HTML ke dalam ISO (agar selalu versi terbaru)
mkdir -p "$ROOT_DIR/iso/airootfs/usr/share/ambaos"
cp -f "$ROOT_DIR/docs/panduan.html" "$ROOT_DIR/iso/airootfs/usr/share/ambaos/panduan.html"

mkdir -p "$REPO_DIR" "$WORK_DIR" "$OUT_DIR"

echo "==> [1/3] Menyiapkan paket calamares (AUR) bila belum ada..."
if ! ls "$REPO_DIR"/calamares-[0-9]*.pkg.tar.zst >/dev/null 2>&1; then
    docker run --rm --privileged -v "$REPO_DIR:/out" -e CALAMARES_COMMIT="${CALAMARES_COMMIT:-}" "$IMAGE" bash -c '
        set -e
        pacman -Sy --noconfirm base-devel git sudo >/dev/null
        useradd -m builder
        echo "builder ALL=(ALL:ALL) NOPASSWD: ALL" > /etc/sudoers.d/builder
        chmod 0440 /etc/sudoers.d/builder
        git clone -q https://aur.archlinux.org/calamares.git /tmp/calamares
        if [[ -n "${CALAMARES_COMMIT:-}" ]]; then
            git -C /tmp/calamares checkout -q "$CALAMARES_COMMIT"
        fi
        echo "    calamares AUR commit: $(git -C /tmp/calamares rev-parse HEAD)"
        su builder -c "cd /tmp/calamares && makepkg -s --noconfirm --nocheck"
        cp /tmp/calamares/calamares-[0-9]*.pkg.tar.zst /out/
    '
fi
ls -lh "$REPO_DIR"/calamares-[0-9]*.pkg.tar.zst

echo "==> [2/3] Menyiapkan repo lokal + mengecek daftar paket..."
docker run --rm --privileged \
    -v "$ROOT_DIR/iso:/profile:ro" \
    -v "$REPO_DIR:/repo-src:ro" \
    "$IMAGE" bash -c '
        set -e
        pacman -Sy --noconfirm archiso >/dev/null
        rm -rf /ambaos-repo && cp -a /repo-src /ambaos-repo
        repo-add /ambaos-repo/ambaos-local.db.tar.gz /ambaos-repo/calamares-[0-9]*.pkg.tar.zst >/dev/null
        # Baca daftar paket sebagai array (bukan word-splitting string):
        mapfile -t pkgs < <(grep -vE "^[[:space:]]*(#|$)" /profile/packages.x86_64)
        echo "  -> resolusi dependensi semua paket di packages.x86_64:"
        pacman --config /profile/pacman.conf -Sy >/dev/null
        # -Sp = print URL saja (tidak mengunduh) -> memvalidasi nama paket
        if ! pacman --config /profile/pacman.conf -Sp --print-format "%n" \
                "${pkgs[@]}" >/tmp/pkglist.txt 2>/tmp/pkgerr.txt; then
            echo "  !! Ada paket yang tidak bisa di-resolve:"; cat /tmp/pkgerr.txt; exit 1
        fi
        echo "  -> $(wc -l </tmp/pkglist.txt) paket siap dipasang."
    '

echo "==> [3/3] Membangun ISO (10-30 menit tergantung koneksi & CPU)..."
docker run --rm --privileged \
    -v "$ROOT_DIR/iso:/profile:ro" \
    -v "$REPO_DIR:/repo-src:ro" \
    -v "$WORK_DIR:/work" \
    -v "$OUT_DIR:/out" \
    "$IMAGE" bash -c '
        set -e
        pacman -Sy --noconfirm archiso >/dev/null
        rm -rf /ambaos-repo && cp -a /repo-src /ambaos-repo
        repo-add /ambaos-repo/ambaos-local.db.tar.gz /ambaos-repo/calamares-[0-9]*.pkg.tar.zst >/dev/null
        mkarchiso -v -w /work -o /out /profile
    '

echo
echo "==> Selesai. ISO ada di:"
ls -lh "$OUT_DIR"/*.iso
