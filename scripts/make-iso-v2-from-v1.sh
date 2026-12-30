#!/usr/bin/env bash
# =====================================================================
#  make-iso-v2-from-v1.sh - buat ISO AmbaOS 2.0 dari ISO rilis v1.0
#
#  Cara kerja: unduh ISO v1.0 dari rilis GitHub, ekstrak airootfs.sfs,
#  timpa isinya dengan pohon iso/airootfs dari checkout ini (v2.0),
#  perketat pacman.conf + kunci root + kompilasi ulang dconf di chroot,
#  kemas ulang squashfs (zstd level 8, seperti profiledef.sh), lalu
#  sunting ISO dengan xorriso TANPA mengubah setup boot aslinya.
#
#  Hasil: out/ambaos-v2.0-from-v1-x86_64.iso
#  Perbedaan vs build dari-nol: paket di dalamnya adalah paket bawaan
#  ISO v1.0 (vintage 2026-12-28), bukan resolusi terbaru hari ini.
#  dhcpcd dihapus & libpwquality dipastikan ada bila host punya pacman;
#  bila tidak, hanya peringatan (layanan dhcpcd memang tidak pernah
#  di-enable, jadi dampaknya nol pada perilaku).
#
#  Syarat host: Linux dengan xorriso, squashfs-tools, sha256sum;
#  root (sudo) untuk unsquashfs/chroot/pacman -r; ruang disk bebas
#  >= 20 GB di WORK_DIR (MIN_FREE_GB=... untuk mengubah; bagian
#  sementara dihapus seiring jalan agar puncak pemakaian kecil);
#  internet untuk mengunduh part ISO v1.0.
#  Host Arch Linux disarankan (pacman), tapi Debian/Ubuntu juga bisa
#  (sudo apt install squashfs-tools xorriso).
#
#  Pemakaian:  sudo ./scripts/make-iso-v2-from-v1.sh
#  Variabel:   WORK_DIR=...  V2_ISO=...  SQUASHFS_LEVEL=8 (3 = lebih
#              cepat & hemat RAM, ISO lebih besar)  KEEP_WORK=1
# =====================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
AIROOTFS_SRC="$ROOT_DIR/iso/airootfs"
WORK_DIR="${WORK_DIR:-$ROOT_DIR/work-v2fromv1}"
V2_ISO="${V2_ISO:-$ROOT_DIR/out/ambaos-v2.0-from-v1-x86_64.iso}"
V1_NAME="ambaos-2026.12.28-x86_64.iso"
V1_SHA256="9679e08366242be578836b4b96cbbfd4b1d3c4e3b39780015f59ed9a3e9cb664"
SQUASHFS_LEVEL="${SQUASHFS_LEVEL:-8}"

say()  { printf '\033[1;33m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;31m[!]\033[0m %s\n' "$*" >&2; }
die()  { printf 'GAGAL: %s\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "jalankan dengan sudo: sudo $0"
[[ -f "$AIROOTFS_SRC/usr/share/ambaos/VERSION" ]] \
    || die "checkout ini bukan AmbaOS v2.0 (file VERSION tidak ada)"
for cmd in xorriso unsquashfs mksquashfs sha256sum sha512sum blkid; do
    command -v "$cmd" >/dev/null 2>&1 || die "perintah wajib tidak ada: $cmd"
done
mkdir -p "$WORK_DIR" "$(dirname "$V2_ISO")"

MIN_FREE_GB="${MIN_FREE_GB:-20}"
say "[0/7] Cek ruang disk di $WORK_DIR (butuh >= ${MIN_FREE_GB} GB)..."
AVAIL_B="$(df --output=avail -B1 "$WORK_DIR" | tail -1 | tr -d ' ')"
if [[ "$AVAIL_B" =~ ^[0-9]+$ ]] && (( AVAIL_B < MIN_FREE_GB * 1024 * 1024 * 1024 )); then
    die "ruang disk hanya $(df -h "$WORK_DIR" | awk 'NR==2{print $4}') bebas; kosongkan atau set WORK_DIR di disk lain"
fi

# --- 1. Unduh & verifikasi ISO v1.0 -------------------------------------
say "[1/7] Menyiapkan ISO v1.0 ($V1_NAME)..."
V1_ISO="$WORK_DIR/$V1_NAME"
if [[ ! -f "$V1_ISO" ]]; then
    mkdir -p "$WORK_DIR/parts"
    if command -v gh >/dev/null 2>&1; then
        gh release download v1.0 -R abri45773-art/amba-os \
            -p 'ambaos-2026.12.28-x86_64.iso.part-*' -D "$WORK_DIR/parts"
    else
        for part in aa ab ac; do
            curl -L --fail -o "$WORK_DIR/parts/$V1_NAME.part-$part" \
                "https://github.com/abri45773-art/amba-os/releases/download/v1.0/$V1_NAME.part-$part"
        done
    fi
    cat "$WORK_DIR"/parts/$V1_NAME.part-* > "$V1_ISO"
fi
GOT_SHA256="$(sha256sum "$V1_ISO" | awk '{print $1}')"
[[ "$GOT_SHA256" == "$V1_SHA256" ]] \
    || die "SHA-256 ISO v1.0 tidak cocok (dapat $GOT_SHA256)"
say "    SHA-256 v1.0 cocok."
# Bagian-bagian unduhan tidak diperlukan lagi; hapus agar puncak disk kecil
# (penting untuk GitHub Actions runner). KEEP_PARTS=1 untuk mempertahankannya.
if [[ "${KEEP_PARTS:-0}" != "1" ]]; then
    rm -rf "$WORK_DIR/parts"
fi

# --- 2. Ekstrak squashfs --------------------------------------------------
say "[2/7] Mengekstrak airootfs.sfs dari ISO v1.0..."
rm -rf "$WORK_DIR/isoextract" "$WORK_DIR/rootfs"
xorriso -osirrox on -indev "$V1_ISO" \
    -extract /ambaos "$WORK_DIR/isoextract" >/dev/null 2>&1
SFS_SRC="$WORK_DIR/isoextract/ambaos/x86_64/airootfs.sfs"
[[ -f "$SFS_SRC" ]] || die "airootfs.sfs tidak ditemukan di ISO v1.0"
# unsquashfs sebagai root mempertahankan kepemilikan root:root asli.
unsquashfs -d "$WORK_DIR/rootfs" "$SFS_SRC" >/dev/null
ROOTFS="$WORK_DIR/rootfs"
rm -rf "$WORK_DIR/isoextract"

# --- 3. Timpa dengan pohon airootfs v2.0 ----------------------------------
say "[3/7] Menimpa isi sistem dengan konfigurasi & skrip v2.0..."
VER="$(tr -d '[:space:]' <"$AIROOTFS_SRC/usr/share/ambaos/VERSION")"

# 3a. Overlay dulu (replikasi langkah 0 customize_airootfs.sh):
#     os-release, hosts, locale.gen, gdm, reflector, skel, pwquality, sshd.
if command -v rsync >/dev/null 2>&1; then
    rsync -a --no-owner --no-group "$AIROOTFS_SRC/usr/share/ambaos/overlay/" "$ROOTFS/"
else
    (cd "$AIROOTFS_SRC/usr/share/ambaos/overlay" && tar -cf - .) \
        | (cd "$ROOTFS" && tar -xpf - --no-same-owner)
fi
if ! grep -q '^IMAGE_VERSION=' "$ROOTFS/usr/lib/os-release"; then
    printf 'IMAGE_ID=ambaos\nIMAGE_VERSION=%s\n' "$VER" >>"$ROOTFS/usr/lib/os-release"
fi

# 3b. Seluruh pohon airootfs v2.0 (kecuali direktori staging overlay/):
if command -v rsync >/dev/null 2>&1; then
    rsync -a --no-owner --no-group --exclude='/usr/share/ambaos/overlay/' \
        "$AIROOTFS_SRC/" "$ROOTFS/"
else
    (cd "$AIROOTFS_SRC" && tar --exclude='./usr/share/ambaos/overlay' -cf - .) \
        | (cd "$ROOTFS" && tar -xpf - --no-same-owner)
fi
# Berkas dari checkout adalah milik pengguna yang menjalankannya;
# di sistem asli semuanya root:root (home liveuser tidak disentuh).
chown -R root:root "$ROOTFS/etc" "$ROOTFS/usr" "$ROOTFS/root"
chmod 0755 "$ROOTFS"/usr/local/bin/ambaos-* 2>/dev/null || true

# --- 4. Pacman: perketat SigLevel di sistem hasil transplantasi -----------
say "[4/7] Memperketat $ROOTFS/etc/pacman.conf (DatabaseRequired)..."
# Di build dari-nol ini dilakukan customize_airootfs.sh; di rootfs v1.0
# pacman.conf masih membawa SigLevel longgar bawaan build.
sed -i 's/^SigLevel.*/SigLevel = Required DatabaseRequired/' "$ROOTFS/etc/pacman.conf"
sed -i 's/^LocalFileSigLevel.*/LocalFileSigLevel = Required/' "$ROOTFS/etc/pacman.conf"
grep -q '^SigLevel = Required DatabaseRequired' "$ROOTFS/etc/pacman.conf" \
    || die "SigLevel gagal diperketat"

# --- 5. Penyesuaian paket & kunci root di chroot --------------------------
say "[5/7] Penyesuaian paket (dhcpcd/libpwquality) & kunci root..."
if command -v pacman >/dev/null 2>&1 && [[ -d "$ROOTFS/var/lib/pacman" ]]; then
    if pacman -r "$ROOTFS" -Q dhcpcd >/dev/null 2>&1; then
        pacman -r "$ROOTFS" -R --noconfirm dhcpcd >/dev/null 2>&1 \
            || warn "dhcpcd tidak bisa dihapus dari rootfs (tidak masalah: layanannya tidak di-enable)"
    fi
    if ! compgen -G "$ROOTFS/usr/lib/libpwquality.so*" >/dev/null; then
        pacman -r "$ROOTFS" -Sy --noconfirm libpwquality >/dev/null 2>&1 \
            || warn "libpwquality belum ada & gagal ditambah (pwquality.conf akan tak berefek)"
    else
        say "    libpwquality sudah ada (dependensi calamares)."
    fi
else
    warn "pacman host tidak ada: dhcpcd dibiarkan (layanan tidak di-enable), libpwquality tidak diperiksa"
fi
chroot "$ROOTFS" /usr/bin/usermod -L root >/dev/null 2>&1 || warn "kunci root via chroot gagal - periksa manual"
# Kompilasi ulang profil dconf GNOME (layar kunci 15 mnt, idle 900 dtk):
chroot "$ROOTFS" /usr/bin/dconf update >/dev/null 2>&1 \
    || warn "dconf update di chroot gagal - DB /etc/dconf/db/local akan basi"

# --- 6. Kemas ulang squashfs + sunting ISO --------------------------------
say "[6/7] Mengemas ulang squashfs (zstd level $SQUASHFS_LEVEL)..."
NEW_SFS="$WORK_DIR/airootfs-v2.sfs"
rm -f "$NEW_SFS"
mksquashfs "$ROOTFS" "$NEW_SFS" -noappend -comp zstd \
    -Xcompression-level "$SQUASHFS_LEVEL" -b 1M -processors "$(nproc)"
# Nama berkas di dalam .sha512 harus persis "airootfs.sfs" (dipakai hook archiso).
SHA512_LINE="$(cd "$WORK_DIR" && sha512sum airootfs-v2.sfs)"
printf '%s  airootfs.sfs\n' "$(echo "$SHA512_LINE" | awk '{print $1}')" \
    >"$WORK_DIR/airootfs-v2.sha512"
# rootfs hasil ekstrak tidak diperlukan lagi setelah squashfs jadi;
# hapus sebelum xorriso menulis ISO agar pemakaian disk puncak kecil.
if [[ "${KEEP_WORK:-0}" != "1" ]]; then
    rm -rf "$ROOTFS"
fi

say "    Menyunting ISO (setup boot v1.0 dipertahankan)..."
rm -f "$V2_ISO"
xorriso -indev "$V1_ISO" -outdev "$V2_ISO" \
    -boot_image isolinux force-isohybrid \
    -map "$NEW_SFS" /ambaos/x86_64/airootfs.sfs \
    -map "$WORK_DIR/airootfs-v2.sha512" /ambaos/x86_64/airootfs.sha512 \
    -commit >/dev/null 2>&1

# --- 7. Verifikasi ---------------------------------------------------------
say "[7/7] Verifikasi hasil..."
[[ -f "$V2_ISO" ]] || die "ISO hasil tidak tercipta"
VERIFY_DIR="$WORK_DIR/verify"
rm -rf "$VERIFY_DIR"
unsquashfs -d "$VERIFY_DIR" "$NEW_SFS" \
    usr/share/ambaos/VERSION usr/lib/os-release \
    usr/local/bin/ambaos-postinstall >/dev/null 2>&1 || true
if [[ -f "$VERIFY_DIR/usr/share/ambaos/VERSION" ]] \
   && grep -q "^$VER\$" "$VERIFY_DIR/usr/share/ambaos/VERSION" \
   && grep -q "AmbaOS $VER" "$VERIFY_DIR/usr/lib/os-release"; then
    say "    Isi terverifikasi: VERSION=$VER di squashfs baru."
else
    warn "verifikasi isi squashfs tidak meyakinkan - periksa $VERIFY_DIR manual"
fi
# UUID ISO vs yang tertera di entri boot (archisosearchuuid):
NEW_UUID="$(blkid -o value -s UUID "$V2_ISO" 2>/dev/null || true)"
if [[ -n "$NEW_UUID" ]]; then
    say "    UUID ISO baru: $NEW_UUID"
    say "    WAJIB: bandingkan dengan archisosearchuuid= di menu boot ISO ini"
    say "    (cek dengan: xorriso -osirrox on -indev \"$V2_ISO\" -extract /boot/syslinux/archiso_sys-linux.cfg -)"
    say "    lalu uji boot: $ROOT_DIR/scripts/run-qemu.sh (set ISO=... bila perlu)"
fi
sha256sum "$V2_ISO" | tee "$WORK_DIR/SHA256SUMS-v2-from-v1.txt"

if [[ "${KEEP_WORK:-0}" != "1" ]]; then
    say "Membersihkan sisa verifikasi (WORK_DIR dipertahankan untuk log)..."
    rm -rf "$VERIFY_DIR"
fi

cat <<EOF

==> Selesai: $V2_ISO
    Sebelum dibagikan/diunggah, WAJIB:
    1. Uji boot QEMU/BIOS+UEFI dan instalasi Calamares (password < 8 ditolak,
       ufw aktif, root terkunci, grup docker kosong - lihat docs/REBUILD-ISO-V2.md).
    2. Pecah untuk GitHub (batas 2 GiB/aset):
         split -b 1500M "$V2_ISO" "\$(dirname "$V2_ISO")/ambaos-v2.0-from-v1-x86_64.iso.part-"
         sha256sum "\$(dirname "$V2_ISO")"/ambaos-v2.0-from-v1-x86_64.iso.part-* > SHA256SUMS
    3. Unggah part + SHA256SUMS ke rilis v2.0 di browser GitHub.
EOF
