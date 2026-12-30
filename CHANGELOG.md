# Changelog AmbaOS

Format mengikuti [Keep a Changelog](https://keepachangelog.com/id/1.1.0/).
Versi AmbaOS mengikuti rilis ISO; paket sistemnya tetap rolling dari Arch Linux.

## [2.0.0] - 2026-12-30

Rilis hardening: perbaikan bug skrip + peningkatan keamanan sistem terpasang
dan rantai pasok (supply chain) build/GitHub. Rincian pengujian ada di
`docs/HASIL-UJI.md` bagian v2.0.

### Keamanan (sistem terpasang)

- **Pacman wajib tanda tangan penuh** — `customize_airootfs.sh` menaikkan
  `SigLevel` menjadi `Required DatabaseRequired` dan `LocalFileSigLevel`
  menjadi `Required` setelah repo lokal build-time `[ambaos-local]`
  (yang `TrustAll`) dihapus. Sistem v1.0 mewarisi `DatabaseOptional`.
- **Akun root dikunci** (`usermod -L root`) di build ISO dan di
  `ambaos-postinstall`, termasuk jalur instalasi non-Calamares.
- **Kata sandi lebih kuat** — Calamares: minimal 8 karakter dan
  `allowWeakPasswords: false` (sebelumnya 6 karakter + boleh lemah);
  ditambah `/etc/security/pwquality.conf` (`minlen=8`, `minclass=2`, `difok=3`).
- **Firewall aktif secara bawaan** — `ufw.service` kini di-enable juga di
  sesi live, oleh Calamares (`services-systemd`), dan
  `ambaos-postinstall` menjalankan `ufw --force enable` pada sistem jalan.
- **Grup docker tidak lagi otomatis** — keanggotaan grup docker setara root;
  pengguna menambahkannya manual bila perlu (panduan diperbarui,
  `ambaos-doctor` kini mewarnai bila pengguna ternyata anggota grup docker).
- **sysctl hardening** — `kptr_restrict=2`, `dmesg_restrict=1`,
  `unprivileged_bpf_disabled=1`, `protected_fifos/regular=2`, ICMP redirect
  & source-route dimatikan, `rp_filter=2`, SYN cookies. `ptrace_scope`
  sengaja dibiarkan untuk alur kerja developer (`gdb -p`/`strace -p`).
- **sshd hardening** (bila dinyalakan sendiri) — drop-in
  `10-ambaos-hardening.conf`: `PermitRootLogin no`, `MaxAuthTries 3`,
  `LoginGraceTime 30`, `X11Forwarding no`, client-alive timeout.
- **Layar kunci GNOME** — screensaver mengunci otomatis (idle 15 menit,
  `lock-on-suspend`), sebelumnya idle 30 menit tanpa kunci paksa.
- **Batas journal** — `journald.conf.d/99-ambaos.conf` (`SystemMaxUse=500M`)
  agar spam log satu layanan tidak memenuhi disk.
- **Git** — transport `ext` dimatikan di `/etc/gitconfig` (kelas serangan
  via URL repo jahat, CVE-2022-39253), `fetch.prune=true`.
- **`ambaos-update`** tidak lagi `sudo -E bash` (environment pengguna tidak
  diwariskan ke root); re-exec lewat path absolut.
- **`ambaos-doctor`** kini memeriksa: root terkunci, ufw aktif, sisa
  `NOPASSWD` ala live **di sistem terpasang**, sshd aktif, keanggotaan grup
  docker, dan paket tertunda (`checkupdates`).

### Keamanan build & GitHub

- Skrip build mencatat commit AUR Calamares yang dibangun dan mendukung pin
  `CALAMARES_COMMIT=<sha>`; `ARCH_IMAGE` didokumentasikan dapat dipin ke digest.
- Builder Docker: `chmod 0440` pada sudoers builder (container sekali pakai).
- `scripts/check-security.sh` (baru): gerbang regresi hardening + konsistensi
  versi, dijalankan `scripts/lint.sh` dan CI.
- **GitHub**: workflow CI (`.github/workflows/ci.yml`, izin `contents: read`),
  Dependabot untuk Actions, dan `.github/SECURITY.md` (pelaporan privat).

### Perbaikan bug

- **[Kritis] `ambaos-postinstall --chroot` tanpa argumen menggantung tanpa
  henti** (`shift 2` gagal atas 1 argumen lalu loop berulang) — kini keluar dengan kode 2 dengan pesan jelas. Sekalian: opsi tak dikenal ditolak,
  nama pengguna divalidasi (regex + benar-benar ada + bukan root) sebelum
  dipakai `usermod`/`runuser`/`chown`.
- `ambaos-extras`: FIFO memakai `mktemp -u` (nama ditebak sebelum dibuat —
  celah race/symlink). Kini satu `mktemp -d` privat + `trap` pembersihan
  LOG/FIFO/proses zenity.
- `scripts/check-packages.sh`: komentar ber-indent (`  # catatan`) terbaca
  sebagai nama paket; parser kini strip dulu. Ditambah header User-Agent.
- `scripts/build-iso.sh`: direktori sementara kini dibersihkan juga saat
  gagal (`trap`), `repo/` dibuat bila belum ada, kegagalan menemukan
  pengguna builder kini dilaporkan jelas, path diteruskan ke `bash -c`
  lewat env (bukan interpolasi string).
- `scripts/build-iso-docker.sh`: daftar paket dibaca sebagai array
  (`mapfile`), bukan word-splitting string.
- `scripts/run-qemu.sh`: `--disk` kini divalidasi bilangan bulat positif;
  pemilihan ISO terbaru tidak lagi mem-parsing `ls`; salinan OVMF vars
  kini dibersihkan setelah QEMU keluar (sebelumnya menumpuk di `/tmp`).
- `Makefile clean`: menolak `OUT_DIR` berbahaya (`/`, `.`, `..`, `$HOME`,
  `/usr`, dst.) — sebelumnya `make clean OUT_DIR=/` berarti `rm -rf /`.
  Daftar `.PHONY` diperbaiki (target `calamares` yang tidak ada dihapus,
  `run-bios` ditambahkan) dan target `lint`/`check-security` ditambahkan.
- `ambaos-welcome`: penanda "sudah tampil" kini ditulis setelah zenity
  terbukti ada (sebelumnya welcome bisa hangus permanen bila zenity gagal
  pada login pertama).
- `ambaos-doctor`: race `pipefail | grep -q`, loop grup yang berjalan sekali,
  dan nilai kosong dari `df`.
- Jumlah paket pada dokumentasi diluruskan: **159 paket** (159 baris nyata
  di `packages.x86_64`, bukan 158). `dhcpcd` dihapus dari daftar paket
  (DHCP ditangani NetworkManager; dua daemon DHCP adalah sumber konflik),
  `libpwquality` ditambahkan eksplisit.

### Berubah

- Versi: `iso/airootfs/usr/share/ambaos/VERSION` menjadi **sumber tunggal**
  versi (2.0); `customize_airootfs.sh` membaca IMAGE_VERSION darinya dan
  `check-security.sh` memastikannya cocok dengan branding Calamares,
  `os-release`, dan dialog Tentang.
- URL pada `os-release` kini menunjuk repositori AmbaOS (sebelumnya
  menunjuk situs Arch Linux, termasuk PRIVACY_POLICY_URL yang keliru).

### Catatan peningkatan dari 1.0

Instalasi baru v2.0 langsung mendapat semua hardening di atas. Untuk sistem
1.0 yang sudah terpasang: jalankan `sudo ambaos-update`, lalu
`sudo ufw --force enable`, kunci root (`sudo usermod -L root`), dan periksa
keanggotaan grup docker Anda (`id -Gn`). Password lama tidak otomatis berubah;
ganti bila kurang dari 8 karakter (`passwd`).

## [1.0.0] - 2026-12-28

Rilis pertama: ISO live & installer berbasis Arch Linux, desktop GNOME,
Calamares (offline), tumpukan alat coding, kernel `linux` + `linux-lts`,
swap zram. Artefak ISO `ambaos-2026.12.28-x86_64.iso` pada rilis GitHub v1.0.
