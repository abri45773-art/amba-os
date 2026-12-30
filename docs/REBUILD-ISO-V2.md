# Membuat ISO AmbaOS 2.0 dari ISO v1.0 (transplantasi)

ISO pada rilis GitHub v2.0 saat ini **belum disertakan** karena lingkungan
pembuat rilis tidak bisa membangun/mengunduh/mengunggah ISO (tidak ada
Docker/KVM, host unduhan aset `release-assets.githubusercontent.com` dan
unggahan `uploads.github.com` tidak terjangkau, mirror Arch tidak terjangkau).
Dokumen ini cara tercepat menghasilkan ISO v2.0: pakai ISO resmi v1.0 yang
sudah ada, lalu timpa isi sistemnya dengan konfigurasi & skrip v2.0.
Skrip otomatisnya: `scripts/make-iso-v2-from-v1.sh`.

## Bedanya dengan build dari nol

| | Transplantasi (dokumen ini) | Build dari nol (`build-iso-docker.sh`) |
|---|---|---|
| Paket sistem | Persis paket ISO v1.0 (2026-12-28) | Resolusi terbaru saat build |
| Konfigurasi, skrip, keamanan | **Sama persis v2.0** | v2.0 |
| Waktu | ±5–15 menit (tanpa unduh 3,2 GB paket) | 10–30 menit + unduh paket |
| Risiko | Setup boot dipertahankan apa adanya; wajib uji boot | Jalur resmi mkarchiso |

Perbedaan paket yang ditangani skrip secara best-effort (butuh `pacman` di host):
`dhcpcd` dihapus dari rootfs, `libpwquality` dipastikan ada. Bila gagal, hanya
peringatan — layanan `dhcpcd` memang tidak pernah di-enable di kedua versi.

## Syarat

- Linux (Arch disarankan) dengan: `xorriso`, `squashfs-tools` (`unsquashfs` +
  `mksquashfs`), `sha256sum`/`sha512sum`, `blkid`.
  - Arch: `sudo pacman -S xorriso squashfs-tools`
  - Debian/Ubuntu: `sudo apt install squashfs-tools xorriso`
- Hak root (`sudo`), ruang disk bebas **≥ 20 GB** untuk direktori kerja
  (skrip menghapus bagian sementara seiring jalan; `MIN_FREE_GB=…` mengubah ambang).
- Internet untuk mengunduh 3 bagian ISO v1.0 (±4,5 GB) dari rilis v1.0.
- Checkout repo ini pada versi v2.0 (ada `iso/airootfs/usr/share/ambaos/VERSION`).

## Cara menjalankan

```bash
sudo ./scripts/make-iso-v2-from-v1.sh
# hasil: out/ambaos-v2.0-from-v1-x86_64.iso
```

Yang dilakukan skrip, langkah demi langkah:

1. Unduh `part-aa/ab/ac` ISO v1.0 dari rilis v1.0, gabung, **verifikasi
   SHA-256** `9679e083…664` (gagal cocok = berhenti).
2. Ekstrak `airootfs.sfs`, uraikan squashfs sebagai root (kepemilikan
   `root:root` dipertahankan).
3. Timpa dengan seluruh pohon `iso/airootfs` v2.0 — tahap overlay
   (os-release, pwquality, sshd hardening, skel, gdm, reflector) diterapkan
   seperti `customize_airootfs.sh`, lalu sisanya (Calamares, dconf, sysctl,
   jurnal, skrip `ambaos-*`, panduan, wallpaper, file `VERSION`).
4. Di rootfs hasil transplantasi: `SigLevel = Required DatabaseRequired`,
   hapus `dhcpcd`, pastikan `libpwquality`, kunci root, kompilasi ulang
   profil dconf (`dconf update` di chroot).
5. Kemas ulang squashfs (zstd level 8, blok 1 MiB — sama seperti
   `profiledef.sh`), buat `airootfs.sha512` baru.
6. Sunting ISO v1.0 dengan xorriso: ganti hanya `airootfs.sfs` +
   `airootfs.sha512`; setup boot (El Torito UEFI/BIOS, isohybrid, label)
   dipertahankan apa adanya.
7. Verifikasi isi squashfs baru (VERSION & os-release benar-benar 2.0),
   cetak UUID ISO baru untuk dibandingkan dengan `archisosearchuuid=`
   di menu boot, dan SHA-256 ISO hasil.

Variabel: `WORK_DIR=` (default `work-v2fromv1/`), `V2_ISO=` (path hasil),
`SQUASHFS_LEVEL=3` (lebih cepat/hemat RAM, ISO lebih besar), `KEEP_WORK=1`,
`KEEP_PARTS=1`, `MIN_FREE_GB=20`.

## Cara otomatis lewat GitHub Actions (disarankan)

Workflow siap-tempel ada di `docs/github/workflows/transplant-iso.yml`.
Token otomasi tidak bisa membuat berkas di `.github/workflows/` (403 izin
`workflows`), jadi pemilik repo menempelkannya **satu kali** lewat web UI:

1. <https://github.com/abri45773-art/amba-os> → **Add file → Create new file**
2. Nama berkas: `.github/workflows/transplant-iso.yml`
3. Salin isi berkas `docs/github/workflows/transplant-iso.yml` mulai baris
   `name:` ke bawah → **Commit changes**
4. Tab **Actions** → *Transplant ISO v1.0 menjadi v2.0* → **Run workflow**

Runner GitHub mengunduh ISO v1.0 dari rilis, menjalankan skrip transplantasi
ini, memecah hasilnya (< 2 GiB/aset) dan mengunggahnya ke **rilis v2.0**
beserta `SHA256SUMS` — tanpa perlu komputer lokal. Tetap lakukan uji boot
QEMU pada ISO hasil unduhan sebelum dibagikan luas.

## Verifikasi wajib sebelum dibagikan

Jangan unggah ISO hasil transplantasi sebelum lolos uji ini:

```bash
ISO=out/ambaos-v2.0-from-v1-x86_64.iso ./scripts/run-qemu.sh           # UEFI
ISO=out/ambaos-v2.0-from-v1-x86_64.iso ./scripts/run-qemu.sh --bios    # BIOS
```

- Boot langsung ke desktop live (bukan loop/menuju menu berulang = ciri
  `archisosearchuuid` berubah; bila begitu, pakai build dari nol).
- Instalasi Calamares sampai selesai, lalu di sistem terpasang:
  - password < 8 karakter **ditolak** installer;
  - `passwd -S root` menunjukkan `L` (terkunci);
  - `sudo ufw status` → `Status: active`;
  - `id -Gn` → grup **docker tidak ada**;
  - `grep '^SigLevel' /etc/pacman.conf` → `Required DatabaseRequired`;
  - `ambaos-doctor` bagian Keamanan hijau semua;
  - `cat /usr/share/ambaos/VERSION` → `2.0`, `grep PRETTY_NAME /etc/os-release` → AmbaOS 2.0.
- Bila semua lolos, pecah & unggah:

```bash
split -b 1500M out/ambaos-v2.0-from-v1-x86_64.iso out/ambaos-v2.0-from-v1-x86_64.iso.part-
cd out && sha256sum ambaos-v2.0-from-v1-x86_64.iso.part-* > SHA256SUMS && cd ..
# lalu unggah ketiga part + SHA256SUMS ke rilis v2.0 lewat browser GitHub
```

## Manfaat lain cara ini

Karena paketnya persis ISO v1.0 yang sudah teruji boot di rilis pertama,
risiko *boot tidak bisa* lebih kecil daripada build dengan paket terbaru di
hari yang sama nilainya. Konsekuensinya versi paket tertinggal ±2 hari dari
build dari nol — setelah ISO transplantasi terbit, tetap disarankan membuat
build dari nol (`scripts/build-iso-docker.sh`) sebagai rilis ISO v2.0 resmi
berikutnya dan mengganti asetnya bila sudah terverifikasi.
