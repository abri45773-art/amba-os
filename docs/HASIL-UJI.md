# Laporan build & pengujian

## Pembaruan v2.0 (2026-12-30) — audit bug & hardening, level sumber

Bagian bawah dokumen ini adalah catatan build **v1.0** yang historis dan tidak diubah.
Rilis v2.0 adalah perbaikan sumber (tanpa perubahan pendekatan build): audit keamanan
penuh terhadap semua skrip/konfigurasi, perbaikan bug yang ditemukan, dan hardening
sistem terpasang (detail: `CHANGELOG.md`).

**Penting:** ISO v2.0 **belum dibangun ulang** saat catatan ini ditulis — audit v2.0
dikerjakan di lingkungan tanpa Docker/KVM dan tanpa akses mirror Arch Linux
(jaringan sandbox terbatas), jadi tidak ada ISO/SHA-256 baru yang diklaim di sini.
Cara memproduksinya sama seperti v1.0: `./scripts/build-iso-docker.sh`, lalu
`./scripts/run-qemu.sh` untuk uji boot, dan perbarui bagian ini dengan hasil build nyata.

Yang sudah diverifikasi pada v2.0 (dijalankan di lingkungan audit):

| Pemeriksaan | Hasil |
|---|---|
| `bash -n` semua skrip (16 berkas termasuk `profiledef.sh`) | Lolos |
| `shellcheck -S warning` semua skrip | Bersih (sebelumnya 5 warning: SC2054/SC2337/SC2043/SC2034/SC2012) |
| Validasi YAML semua `iso/airootfs/etc/calamares/**/*.conf` + workflow CI (PyYAML) | Valid (27 berkas) |
| `scripts/check-security.sh` (32 pemeriksaan: versi, password, SigLevel, root-lock, NOPASSWD, sysctl, ufw, sshd, docker, paket) | Semua lulus |
| Regresi `ambaos-postinstall --chroot` tanpa argumen | **Hang (timeout 124s) → kini keluar kode 2 seketika** |
| Validasi argumen `--ngawur` (postinstall, update) & `--disk abc` (run-qemu) | Ditolak rapi (exit 2) |
| `make clean OUT_DIR=/` | Ditolak (sebelumnya berarti `rm -rf /`); `make clean OUT_DIR=<dir-aman>` tetap bekerja |
| Parser `check-packages.sh` dengan komentar ber-indent | Tidak lagi terbaca sebagai paket |
| `ambaos-doctor` dijalankan end-to-end (sandbox) | Selesai normal, bagian Keamanan tampil |
| Hitung paket `packages.x86_64` | 159 paket nyata (dokumentasi lama salah tulis 158; `dhcpcd` dihapus, `libpwquality` ditambah) |

Belum terverifikasi untuk v2.0 (butuh build nyata): isi squashfs hasil pacstrap dengan
paket-paket terbaru, boot QEMU/UEFI-BIOS dari bootloader asli, dan instalasi Calamares
penuh (terutama: password min. 8, ufw aktif pasca-instalasi, root terkunci, grup docker
kosong). Script `lint.sh` + CI GitHub kini menjaga pemeriksaan level sumber di atas
tidak regresi pada setiap perubahan.

---

Semua catatan v1.0 di bawah ini dikerjakan di lingkungan build (Ubuntu 22.04, Docker 27, 5 vCPU, 8 GB RAM,
tanpa KVM) memakai `scripts/build-iso-docker.sh`.

## 1. Artefak

| Item | Nilai |
|---|---|
| Berkas | `out/ambaos-2026.12.30-x86_64.iso` (ISO perbaikan; rilis `v1.0` memakai `ambaos-2026.12.28-x86_64.iso`) |
| Ukuran | 4 546 895 872 byte (≈ 4,23 GiB) |
| SHA-256 | `95f0278744a9b125280d09709272343abaabfaa677e144fd24091395974565d1` (lihat `out/SHA256SUMS`) |
| Label volume | `AMBAOS_202612` |
| Paket terpasang di live | 1150 paket (158 paket diminta + dependensi) |
| Waktu build | ± 11 menit (unduh 3,2 GB + pacstrap + squashfs zstd-8 + ISO) |

> Angka SHA-256 di atas adalah untuk ISO final setelah perbaikan sesi live (Wayland), paket `zenity`,
> dan pemasangan AUR dari GUI; nilai pastinya selalu bisa dicek dengan `sha256sum out/*.iso` dan
> dibandingkan dengan `out/SHA256SUMS`. ISO lama `2026.12.28` (rilis `v1.0`) punya SHA-256
> `9679e08366242be578836b4b96cbbfd4b1d3c4e3b39780015f59ed9a3e9cb664`.
>
> ISO ini dirakit ulang tanpa membangun ulang squashfs: mkarchiso (archiso 92) menandai tiap tahap dengan
> berkas penanda di work dir (`base._*`, `build._*`, `iso._*`). Dengan menghapus penanda tahap bootmode dan
> tahap ISO, hanya konfigurasi boot + image ISO yang dibuat ulang (± 1,5 menit), sedangkan `airootfs.sfs`
> dipakai apa adanya.

## 2. Yang berhasil diverifikasi

### 2.1 Struktur ISO (`xorriso`)

- **El Torito**: 2 image — BIOS (`/boot/syslinux/isolinux.bin`) dan UEFI (`/EFI/BOOT/BOOTX64.EFI`), plus
  `isohybrid-suitable`.
- **System area**: MBR isohybrid + GPT (bisa di-`dd` ke USB dan boot di BIOS maupun UEFI).
- **Isi**: `/ambaos/x86_64/airootfs.sfs` + `airootfs.sha512`, `/ambaos/boot/x86_64/{vmlinuz-linux,vmlinuz-linux-lts,initramfs-linux.img,initramfs-linux-lts.img}`,
  `/loader/{loader.conf,entries/01-ambaos-linux.conf,entries/02-ambaos-linux-safe.conf}`, `/boot/syslinux/*`, `/boot/grub/*`.
- Entri systemd-boot hasil substitusi mkarchiso benar:
  `linux /ambaos/boot/x86_64/vmlinuz-linux`, `options archisobasedir=ambaos archisosearchuuid=… quiet systemd.firstboot=0`.

### 2.2 Isi sistem live (squashfs diekstrak dan diperiksa)

| Pemeriksaan | Hasil |
|---|---|
| `/etc/os-release` | `NAME="AmbaOS"`, `PRETTY_NAME="AmbaOS 1.0 (Arch Linux)"`, `ID=ambaos`, `ID_LIKE=arch` |
| Pengguna live | `liveuser` UID 1000, grup `liveuser`, password ter-hash (`$y$…`) |
| `sudo` live | `/etc/sudoers.d/10-liveuser` mode `0440`, NOPASSWD |
| GDM | `AutomaticLogin=liveuser`, sesi Wayland (GNOME 51 tidak punya sesi X11) |
| `display-manager.service` | symlink → `gdm.service` |
| Layanan aktif | `bluetooth`, `cups` (+socket/path), `NetworkManager`, `gdm`, `systemd-timesyncd`, `fstrim.timer`, `fwupd-refresh.timer`, `power-profiles-daemon` |
| dconf | `/etc/dconf/db/local` terkompilasi; `dconf dump /org/gnome/shell/` menunjukkan `enabled-extensions` = dash-to-panel, appindicator (`appindicatorsupport@rgcjonas.gmail.com`), ding, caffeine; `favorite-apps` memakai `code-oss.desktop` |
| Sesi grafis | `gnome-shell 51.2`, `gdm 51.2`; hanya ada `/usr/share/wayland-sessions` (tidak ada `xsessions`) |
| Paket GUI helper | `zenity` terpasang (`/usr/bin/zenity`) untuk `ambaos-welcome` & `ambaos-extras` |
| Ekstensi GNOME | direktori UUID ada semua di `/usr/share/gnome-shell/extensions/` |
| Font | `JetBrainsMonoNerdFont*` terpasang |
| Locale | `locale -a` → `en_US.utf8`, `id_ID.utf8` |
| Calamares | `/etc/calamares/{settings.conf,modules/*.conf,branding/ambaos/{branding.desc,logo.png,welcome.png}}` |
| Skrip bantuan | `/usr/local/bin/ambaos-{welcome,extras,update,info,doctor,postinstall}` mode 0755 |
| Panduan offline | `/usr/share/ambaos/panduan.html` ada di dalam ISO |
| Skel | `.bashrc` (AmbaOS), `.bash_aliases`, `.bash_profile`, `.config/autostart/ambaos-welcome.desktop`, `.config/kitty/kitty.conf` |
| Autostart live | `/home/liveuser/.config/autostart/ambaos-installer.desktop` |
| `pacman.conf` | hanya `core` + `extra` (repo build `[ambaos-local]` sudah dibuang) |
| Initramfs live | hook: base, udev, microcode, modconf, memdisk, archiso, archiso_loop_mnt, block, filesystems, keyboard (tanpa hook PXE), zstd, ±60 MB |
| `/boot` di squashfs | kosong (kernel dipindah ke ISO oleh mkarchiso — normal) |
| `ambaos-info` di chroot | berjalan, menampilkan distro "AmbaOS 1.0 (Arch Linux)" |

### 2.3 Uji boot di QEMU (TCG, tanpa KVM)

Karena sandbox tidak punya `/dev/kvm`, uji boot memakai emulasi TCG penuh:

```
qemu-system-x86_64 -m 3072 -smp 4 -nographic \
  -kernel vmlinuz-linux -initrd initramfs-linux.img \
  -append "archisobasedir=ambaos archisosearchuuid=2026-12-30-05-31-26-00 console=ttyS0 \
           loglevel=4 systemd.show_status=1 systemd.firstboot=0" \
  -drive file=ambaos-2026.12.28-x86_64.iso,media=cdrom,readonly=on
```

Hasil: **lihat bagian 4** (diisi setelah uji ulang).

## 3. Masalah yang ditemukan saat pengujian dan perbaikannya

| # | Masalah | Penyebab | Perbaikan |
|---|---|---|---|
| 1 | `pacstrap` gagal: `filesystem: /usr/lib/os-release exists in filesystem` | 7 file di `airootfs` menimpa file milik paket resmi (os-release, hosts, locale.gen, gdm/custom.conf, reflector.conf, skel `.bashrc`/`.bash_profile`) | Dipindah ke `airootfs/usr/share/ambaos/overlay/` lalu disalin oleh `customize_airootfs.sh` setelah pacstrap |
| 2 | `mkinitcpio`: `ERROR: binary not found: 'nbd-client'` | Hook `archiso_pxe_*` ikut terpasang padahal PXE tidak dipakai | Hook PXE dihapus dari `mkinitcpio.conf.d/archiso.conf`, paket `mkinitcpio-nfs-utils` dibuang |
| 3 | `mksquashfs: Unrecognised compressor option -Xdict-size` | `-Xdict-size` hanya untuk xz, bukan zstd | Opsi dihapus dari `profiledef.sh` |
| 4 | `usermod: group 'docker' does not exist` (diam-diam gagal) | Grup `docker` baru dibuat `systemd-sysusers` saat boot pertama, belum ada saat instalasi | `ambaos-postinstall` membuat grup dengan `groupadd -r docker` bila belum ada |
| 5 | Ekstensi appindicator tidak akan aktif | UUID di dconf salah (`ubuntu-appindicators@ubuntu.com`) | Diganti `appindicatorsupport@rgcjonas.gmail.com` (diverifikasi dari isi paket) |
| 6 | Ikon VS Code tidak muncul di taskbar | Desktop ID sebenarnya `code-oss.desktop`, bukan `code.desktop` | `favorite-apps` diperbaiki |
| 7 | Saat boot live muncul prompt `Please configure the system!` (timezone/root password) | `/etc/machine-id` = `uninitialized` memicu `systemd-firstboot.service`; prompt di tty1 bentrok dengan GDM | `kernel_params_x86_64="systemd.firstboot=0"` di `profiledef.sh` (berlaku untuk semua entri boot). **Catatan**: mkarchiso 92 hanya membaca variabel `kernel_params_<arch>`; `kernel_params="..."` diabaikan tanpa peringatan — itu sebabnya percobaan pertama tampak "sudah diperbaiki" tapi ISO masih memunculkan prompt |
| 8 | Sesi live tidak bisa dibuka (GDM tanpa sesi; autologin gagal) | `/etc/gdm/custom.conf` berisi `WaylandEnable=false`, padahal GNOME 51 hanya menyediakan sesi Wayland (`/usr/share/xsessions` tidak ada) | `WaylandEnable=false` dihapus; Calamares dijalankan lewat `/usr/local/bin/ambaos-installer` yang meneruskan `WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR`, `DISPLAY`, `XAUTHORITY` ke `sudo` |
| 9 | `ambaos-welcome`/`ambaos-extras` langsung keluar ("zenity tidak terpasang") | Paket `zenity` tidak ada di `packages.x86_64` dan tidak ikut grup `gnome` | `zenity` ditambahkan ke `packages.x86_64` |
| 10 | Pemasangan yay/AUR dari GUI gagal (`sudo` minta kata sandi tanpa terminal) | `ambaos-postinstall --yay` memakai `makepkg -si` dan `ambaos-extras` memanggil `yay -S` tanpa `sudo -A` | `--yay` kini `makepkg -f --nodeps` + `pacman -U`; `ambaos-extras` memakai `SUDO_ASKPASS=/usr/local/bin/ambaos-askpass` dan `yay --sudoflags="-A"` |
| 11 | `grub.cfg` memakai `default=...`/`timeout=...` tanpa `set`, dan `syslinux.cfg` mendeklarasikan `UI` dua kali | Salah sintaks GRUB; duplikasi direktif SYSLINUX | Ditambah `set`, `==` diganti `=`, duplikat `UI` dihapus |

## 4. Hasil uji boot akhir

ISO perbaikan (`95f02787…`) di-boot ulang dengan perintah pada bagian 2.3 (TCG, tanpa KVM, ± 1,5 menit sampai
target grafis). Selain log serial, sesi live diperiksa dengan login ke ttyS0 lewat serial:

| Pemeriksaan | Hasil |
|---|---|
| Prompt `Please configure the system!` | **tidak muncul** (`grep -c "Please configure"` = 0) |
| `Initial Setup` / `First Boot Complete` | `[  OK  ] Finished Initial Setup.` → `[  OK  ] Reached target First Boot Complete.` (tanpa input) |
| GDM | `[  OK  ] Started GNOME Display Manager.` |
| Target grafis | `[  OK  ] Reached target Graphical Interface.` |
| Kondisi akhir | konsol `ttyS0` bebas, menunggu di `ambaos-live login:` — tidak ada proses yang menahan layar |
| Autologin GDM (Wayland) | `gdm-autologin: session opened for user liveuser`; `loginctl` menunjukkan sesi `liveuser` di `tty2` |
| Desktop GNOME | `gnome-shell --mode=user` berjalan di sesi live |
| Installer Calamares | proses `/usr/bin/calamares` berjalan sebagai root (diluncurkan `ambaos-installer` dari autostart) |
| Paket GUI | `/usr/bin/zenity` tersedia (`zenity 4.2.2-1`) |

Parameter `systemd.firstboot=0` juga sudah tertanam di semua jalur boot di dalam ISO (diperiksa dengan
`xorriso`/`mcopy`): `loader/entries/01-ambaos-linux.conf`, `loader/entries/02-ambaos-linux-safe.conf`,
`boot/syslinux/archiso_sys-linux.cfg` (dua entri), `boot/grub/loopback.cfg`, dan salinan yang sama di dalam
`efiboot.img` (partisi EFI untuk boot UEFI).

## 5. Yang BELUM diuji

- Instalasi penuh lewat Calamares ke disk (butuh sesi grafis; tidak mungkin di sandbox tanpa KVM/display).
  Yang sudah diverifikasi: seluruh file konfigurasi modul ada dan valid (YAML), nama modul cocok dengan
  Calamares 3.4.2, dan semua path yang dirujuk (sfs, vmlinuz, modul, skrip) ada di dalam ISO.
- Boot lewat bootloader asli (syslinux/GRUB/systemd-boot dari menu) — uji QEMU memakai direct kernel boot
  dengan parameter yang sama seperti entri boot. Struktur boot (El Torito, isohybrid, entri) sudah diperiksa.
- Perangkat keras fisik (Wi-Fi, audio, Bluetooth, printer, GPU NVIDIA).
- Sesi grafis GNOME (GDM → autologin → desktop) tidak bisa dilihat tanpa display.

Cara menguji sendiri dengan cepat setelah build:

```bash
./scripts/run-qemu.sh            # butuh /dev/kvm agar nyaman; tanpa itu sangat lambat
```
