# AmbaOS — Arch Linux untuk coding & kerja sehari-hari

**AmbaOS** adalah distro Linux desktop berbasis **Arch Linux** yang sudah disiapkan untuk programmer
(termasuk pemula) dan pekerjaan harian: desktop **GNOME** yang sudah ditata, **installer grafis
Calamares**, dan tumpukan alat ngoding yang siap pakai (VS Code, Git, Python, Node.js, Go, Rust, PHP,
Java, Docker). Semua paket berasal dari repo resmi Arch; AmbaOS hanya menambahkan pemilihan paket,
konfigurasi, skrip bantuan, dan branding.

> **Status proyek:** ISO dibangun dengan `archiso` (skrip resmi Arch). Hasil build dan catatan
> pengujian ada di bagian [Hasil build](#hasil-build).
> **Versi:** 2.0 (2026-12-30) — hardening keamanan + perbaikan bug;
> lihat [CHANGELOG.md](CHANGELOG.md) dan `docs/HASIL-UJI.md` bagian v2.0.
>
> **Repositori:** <https://github.com/abri45773-art/amba-os> · Lisensi: GPL-3.0

---

## 1. Fitur utama

| Kategori | Isi |
|---|---|
| Basis | Arch Linux rolling release, kernel `linux` + `linux-lts` (cadangan), `zram` sebagai swap |
| Desktop | GNOME + ekstensi `dash-to-panel` (taskbar ala Windows), `desktop-icons-ng`, `appindicator`, `caffeine`; tema gelap, font JetBrains Mono Nerd Font |
| Installer | **Calamares** (grafis, offline) — partisi otomatis/manual, ext4, GRUB UEFI+BIOS, dual-boot Windows. Fallback: `archinstall` (mode teks) |
| Coding | VS Code (Code OSS), Neovim, kitty, tmux, git + gh + lazygit, Python + pip + uv, Node.js + pnpm, Go, Rust, PHP + Composer, JDK 21, Docker + Compose, clang/cmake/ninja, gdb, shellcheck |
| CLI harian | `eza`, `bat`, `ripgrep`, `fd`, `fzf`, `jq`, `yq`, `btop`, `fastfetch`, `plocate`, `meld` |
| Kerja kantor | LibreOffice Fresh (+ bahasa Indonesia), Firefox, Thunderbird, VLC, CUPS, Deja Dup (backup), GIMP? (opsional via `ambaos-extras`) |
| Keamanan | `ufw` aktif bawaan (tolak koneksi masuk), akun root terkunci, password min. 8 karakter (pwquality), pacman wajib tanda tangan (`DatabaseRequired`), layar kunci otomatis 15 menit, pemeriksaan keamanan di `ambaos-doctor`, Flathub untuk aplikasi sandbox |
| Bantuan | `ambaos-welcome` (GUI), `ambaos-extras` (pasang aplikasi 1 klik), `ambaos-update`, `ambaos-info`, `ambaos-doctor`, `ambaos-installer`, panduan HTML offline |

## 2. Isi repositori

```
ambaos/
├── iso/                         # profil archiso (sumber utama ISO)
│   ├── profiledef.sh            # nama, label, opsi kompresi, boot mode
│   ├── packages.x86_64          # daftar paket (159 paket)
│   ├── pacman.conf              # repo core/extra + repo lokal build
│   ├── efiboot/ grub/ syslinux/ # menu boot UEFI & BIOS
│   └── airootfs/                # isi sistem live = juga isi sistem terpasang
│       ├── etc/                 # locale, gdm, dconf, skel, calamares, sudoers, sysctl, zram
│       ├── usr/local/bin/       # ambaos-installer, -welcome, -extras, -update, -info, -doctor, -postinstall, -askpass
│       ├── usr/share/ambaos/    # panduan HTML, .desktop khusus live
│       └── root/customize_airootfs.sh  # dijalankan mkarchiso di chroot saat build
├── repo/                        # paket lokal hasil build (calamares dari AUR)
├── scripts/
│   ├── build-iso-docker.sh      # build ISO dari host apa pun yang punya Docker
│   ├── build-iso.sh             # build ISO di Arch Linux asli
│   ├── run-qemu.sh              # uji ISO di QEMU (UEFI/BIOS)
│   ├── check-packages.sh        # validasi nama paket ke repo resmi Arch
│   ├── lint.sh                  # gerbang CI: bash -n + ShellCheck + YAML + check-security
│   └── check-security.sh        # cek regresi hardening & konsistensi versi
├── docs/panduan.html            # panduan lengkap (juga disalin ke dalam ISO)
├── .github/                     # CI lint, Dependabot, SECURITY.md (pelaporan kerentanan privat)
├── Makefile                     # termasuk: make lint, make check-security
└── out/                         # hasil build: ambaos-YYYY.MM.DD-x86_64.iso
```

## 3. Membuat ISO

### 3.1 Dari host apa pun (Docker) — direkomendasikan

```bash
# butuh Docker yang bisa menjalankan container --privileged
./scripts/build-iso-docker.sh        # atau: make iso-docker
```

Skrip ini akan:
1. mem-build paket `calamares` dari AUR sekali saja (disimpan di `repo/`, ~10 menit),
2. memvalidasi semua nama paket,
3. menjalankan `mkarchiso` di container `archlinux:latest`.

Hasil: `out/ambaos-YYYY.MM.DD-x86_64.iso` (sekitar 2,5–3,5 GB).

### 3.2 Di Arch Linux asli

```bash
sudo pacman -S archiso
sudo ./scripts/build-iso.sh          # atau: make iso
```

### 3.3 Opsi build yang bisa diubah

| Ingin | Ubah di |
|---|---|
| Nama/label/versi distro | `iso/profiledef.sh` (`iso_name`, `iso_label`, `iso_publisher`, `iso_version`) |
| Ukuran ISO (kompresi) | `iso/profiledef.sh` → `airootfs_image_tool_options` (default `zstd` level 8; `xz` lebih kecil tapi jauh lebih lama) |
| Menambah/menghapus paket | `iso/packages.x86_64` |
| Boot mode | `iso/profiledef.sh` → `bootmodes` (`bios.syslinux`, `uefi.systemd-boot`) |
| Parameter kernel tambahan | `iso/profiledef.sh` → `kernel_params_x86_64` (bukan `kernel_params`; mkarchiso 92 mengabaikan nama tanpa `<arch>`) |

## 4. Mencoba ISO

```bash
./scripts/run-qemu.sh            # UEFI, RAM 4G, 4 vCPU, disk kosong 24G
./scripts/run-qemu.sh --bios     # mode BIOS
```

Di dalam VM: tunggu sampai desktop GNOME muncul → installer Calamares terbuka otomatis.
Login live: pengguna `liveuser`, password `liveuser`.

## 5. Memasang ke USB / disk

```bash
# Linux (hati-hati: /dev/sdX adalah USB Anda, semua isinya akan hilang!)
sudo dd if=out/ambaos-*.iso of=/dev/sdX bs=4M status=progress oflag=sync

# Windows: gunakan Rufus (mode DD) atau balenaEtcher
# Ventoy juga didukung (taruh ISO apa adanya di USB Ventoy)
```

## 6. Instalasi (Calamares)

1. Boot dari USB → pilih **AmbaOS Live**.
2. Desktop muncul, installer terbuka otomatis (kalau tidak: ikon *Pasang AmbaOS* atau perintah `ambaos-installer`).
3. Ikuti halaman: **Sambutan → Bahasa & zona waktu → Keyboard → Partisi → Pengguna → Ringkasan → Pasang**.
4. Setelah selesai, cabut USB dan reboot. GRUB akan menampilkan **AmbaOS** (plus `linux-lts` sebagai cadangan).

Detail langkah, termasuk dual-boot Windows dan partisi manual, ada di [`docs/panduan.html`](docs/panduan.html).

## 7. Perintah khas AmbaOS (setelah terpasang)

| Perintah | Fungsi |
|---|---|
| `ambaos-welcome` | Pusat kendali: update, aplikasi tambahan, firewall, info, doctor, panduan |
| `ambaos-update` | Update pacman + Flatpak + AUR (kalau `yay` terpasang) dalam satu perintah |
| `ambaos-extras` | Pasang Chrome, Discord, Spotify, Android Studio, GIMP, OBS, dll. (pacman/Flatpak/AUR) |
| `ambaos-info` | Ringkasan CPU/RAM/disk/GPU/jaringan (enak untuk minta bantuan) |
| `ambaos-doctor` | Cek masalah umum: Secure Boot, disk, layanan gagal, lock pacman, swap, audio, firewall, akun root terkunci, sisa sudo tanpa password, sshd, grup docker, update tertunda |
| `sudo ambaos-postinstall --yay` | Pasang AUR helper `yay` |

Alias bash yang sering dipakai: `update`, `install`, `search`, `remove`, `clean`, `gs`, `gc`, `gp`, `ll`, `la`, `lt`, `..`, `serve`, `myip`, `venv`, `t` (tmux). Lihat lengkap: `alias`.

## 8. Keputusan desain (dan alasannya)

| Keputusan | Alasan |
|---|---|
| **GNOME** + `dash-to-panel` | Paling ramah pemula; taskbar + menu aplikasi mirip Windows |
| **Sesi live dan terpasang sama-sama Wayland** | GNOME 51+ hanya menyediakan sesi Wayland (tidak ada `/usr/share/xsessions`), jadi `WaylandEnable=false` membuat sesi live tidak bisa dibuka. Calamares dijalankan lewat `ambaos-installer` yang meneruskan variabel tampilan ke `sudo` |
| **Ext4 saja** | Paling stabil, paling mudah dirawat, cocok dengan GRUB tanpa trik subvolume |
| **Tanpa partisi swap, pakai `zram`** | Swap terkompresi di RAM: cepat, hemat disk, tidak perlu ukuran partisi. Konsekuensi: hibernate tidak didukung |
| **Tanpa password root** | Seperti Ubuntu: semua lewat `sudo` (pengguna di grup `wheel`); akun root **dikunci** eksplisit sejak v2.0 (juga di luar Calamares) |
| **Grup docker tidak otomatis (v2.0)** | Keanggotaan grup docker setara root (bisa mount host ke container); tambahkan manual hanya bila perlu |
| **Calamares di-build dari AUR** | Paket `calamares` sudah tidak ada di repo resmi Arch; paket di-build sekali dan disimpan di `repo/` |
| **`linux` + `linux-lts`** | Kalau kernel terbaru bermasalah, `linux-lts` bisa dipilih di menu GRUB |
| **`archinstall` tetap disertakan** | Installer cadangan kalau Calamares bermasalah di perangkat tertentu |

## 9. Keterbatasan yang perlu diketahui

- **Secure Boot**: ISO tidak ditandatangani. Matikan Secure Boot di firmware, atau daftarkan kunci sendiri.
- **Hibernasi**: tidak didukung (tidak ada swap persisten).
- **Instalasi offline** — tidak butuh internet; aplikasi tambahan butuh internet.
- **Paket Calamares** berasal dari AUR (bukan repo resmi) dan di-build lokal oleh skrip build.
- **Sesi live memang longgar** (autologin `liveuser` + sudo/polkit tanpa password) agar installer mudah
  dipakai. Itu hanya berlaku di ISO live dan dihapus installer dari sistem terpasang
  (`ambaos-doctor` memeriksanya) — jangan tinggalkan USB live tertancap sembarangan.
- **Naik dari 1.0**: hardening sistem terpasang tidak berlaku surut sendiri. Jalankan `sudo ambaos-update`
  lalu `sudo ufw --force enable` dan `sudo usermod -L root`; ganti password yang lebih pendek dari 8 karakter.
- **Uji otomatis**: boot dan instalasi belum diuji di hardware fisik; lihat bagian *Hasil build* untuk
  apa yang benar-benar sudah diverifikasi di lingkungan build.

## 10. Lisensi

Skrip dan konfigurasi AmbaOS: **GPL-3.0** (GNU General Public License v3.0, lihat `LICENSE`). Arch Linux, GNOME, Calamares, dan paket lain mengikuti
lisensi masing-masing.
