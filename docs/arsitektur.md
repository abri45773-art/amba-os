# Arsitektur teknis AmbaOS

Dokumen ini untuk yang ingin mengubah/men-debug AmbaOS. Untuk panduan pemakaian lihat
[`panduan.html`](panduan.html) atau [`../README.md`](../README.md).

## 1. Alur build (`mkarchiso`)

```
iso/packages.x86_64  ──pacstrap──►  /work/x86_64/airootfs  (sistem live)
iso/airootfs/**      ──salin──────►        │
                                           ├─ customize_airootfs.sh  (chroot)
                                           │    0. overlay → /etc (os-release, hosts, locale.gen, gdm, reflector, skel, pwquality, sshd)
                                           │    1. locale-gen (id_ID + en_US)
                                           │    2. pacman-key init/populate + kunci akun root
                                           │    3. buang [ambaos-local]; SigLevel → Required DatabaseRequired
                                           │    4. useradd liveuser + chpasswd + salin skel
                                           │    5. autostart installer untuk liveuser
                                           │    6. dconf update (kompilasi default GNOME)
                                           │    7. systemctl enable layanan (termasuk ufw + ENABLED=yes)
                                           │    8. preset mkinitcpio → hanya 'default'
                                           └─ mksquashfs (zstd) ─► airootfs.sfs
                                           └─ xorriso ─► out/ambaos-*.iso
```

**Kenapa ada folder `overlay/`?** `pacstrap` menolak menimpa file yang sudah ada di airootfs bila file itu milik
paket resmi (error `exists in filesystem`). File seperti `/etc/os-release` (paket `filesystem`), `/etc/locale.gen`
(`glibc`), `/etc/gdm/custom.conf` (`gdm`), `/etc/skel/.bashrc` (`bash`) karena itu diletakkan di
`airootfs/usr/share/ambaos/overlay/` dan disalin oleh `customize_airootfs.sh` setelah pacstrap selesai.

## 2. Struktur boot

| Mode | Bootloader | Berkas |
|---|---|---|
| UEFI | systemd-boot (di `efiboot.img` FAT + `\EFI\BOOT\BOOTX64.EFI`) | `iso/efiboot/loader/{loader.conf,entries/*.conf}` |
| BIOS | SYSLINUX (isolinux.bin + isohybrid MBR) | `iso/syslinux/*.cfg` |
| Hybrid/loopback | GRUB (`grub.cfg`, `loopback.cfg`) | `iso/grub/*.cfg` |

Kedua entri live memakai `archisobasedir=ambaos archisosearchuuid=%ARCHISO_UUID%`; entri kedua tanpa `quiet`
untuk troubleshooting. Kernel: `vmlinuz-linux` (kernel `linux`), initramfs dibuat oleh hook `archiso`
(`etc/mkinitcpio.conf.d/archiso.conf`).

## 3. Sesi live

1. `archiso` hook memasang squashfs lewat overlayfs → root dapat ditulis.
2. `systemd` menyalakan `gdm.service` (di-enable di chroot build).
3. GDM membaca `etc/gdm/custom.conf` (overlay): **autologin `liveuser`** dengan sesi **Wayland**.
   - GNOME 51+ tidak lagi menyediakan sesi X11 (`/usr/share/xsessions` tidak ada), jadi live memakai
     Wayland. `WaylandEnable=false` justru membuat tidak ada sesi yang bisa dibuka.
4. `liveuser` (UID 1000, grup `wheel`) punya sudo NOPASSWD (`etc/sudoers.d/10-liveuser`) dan aturan polkit
   (`etc/polkit-1/rules.d/49-ambaos-live.rules`).
5. Autostart `~/.config/autostart/ambaos-installer.desktop` → `ambaos-installer` (sudo + meneruskan
   `WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR`, `DISPLAY`, `XAUTHORITY`) setelah 6 detik.
6. `dconf` default (system-db:local) mengatur: tema gelap, taskbar `dash-to-panel` di bawah, ikon desktop,
   aplikasi favorit, wallpaper, tap-to-click, dll.

## 4. Alur instalasi (Calamares 3.4.2)

`iso/airootfs/etc/calamares/settings.conf`:

```
show : welcome → locale → keyboard → partition → users → summary
exec : partition → mount → unpackfs → machineid → [shellprocess@cleanup-live]
       → locale → keyboard → localecfg → fstab → initcpiocfg → initcpio → users
       → displaymanager → networkcfg → hwclock → grubcfg → bootloader
       → services-systemd → preservefiles → [shellprocess@finalize] → umount
show : finished
```

| Modul | Fungsi di AmbaOS |
|---|---|
| `unpackfs` | ekstrak `/run/archiso/bootmnt/ambaos/x86_64/airootfs.sfs` ke partisi tujuan + salin `vmlinuz-linux` & `vmlinuz-linux-lts` ke `/boot` |
| `cleanup-live` | hapus `mkinitcpio.conf.d/archiso.conf` (wajib, kalau tidak initramfs target akan mencari ISO), `gdm/custom.conf`, sudoers/polkit live, `liveuser`, `/etc/calamares` |
| `initcpiocfg` + `initcpio` | tulis ulang HOOKS standar, lalu `mkinitcpio -P` untuk kedua kernel |
| `grubcfg` | tulis `/etc/default/grub` (quiet loglevel=3, `GRUB_DISABLE_OS_PROBER=false`, timeout 5) |
| `bootloader` | `grub-install` UEFI (`--bootloader-id=AmbaOS`, fallback `BOOTX64.EFI`) atau BIOS (`i386-pc`) + `grub-mkconfig` |
| `services-systemd` | enable NetworkManager, bluetooth, cups, gdm, fstrim.timer, timesyncd, power-profiles-daemon, docker, ufw |
| `finalize` | jalankan `ambaos-postinstall --chroot <user>` (kunci root, firewall, folder `~/Projects`, zram, sysctl, dll.), `dconf update` |
| `preservefiles` | simpan log installer ke `/var/log/Calamares.log` dan `~/installation.log` |

Catatan penting:

- **Tidak ada partisi swap** (`userSwapChoices: [none, file]`); swap disediakan `zram-generator`.
- **Hanya ext4** (`availableFileSystemTypes: [ "ext4" ]`) — paling aman dengan GRUB dan paling mudah dirawat.
- **Tanpa password root** (`setRootPassword: false` + `usermod -L root` di customize/postinstall), pengguna di grup `wheel`.
- **Password minimal 8 karakter**, password lemah ditolak (`allowWeakPasswords: false` + pwquality).
- **Grup docker tidak ditambahkan otomatis** sejak v2.0 (setara root; lihat CHANGELOG).
- `liveuser` dikunci (`usermod -L -s nologin`) sebelum `userdel` supaya kalau penghapusan gagal akunnya tetap mati.

## 5. Isi sistem terpasang = isi airootfs

Tidak ada paket tambahan yang diunduh saat instalasi (offline). Karena itu paket yang dipasang di
`packages.x86_64` otomatis ada di sistem terpasang. Konsekuensinya:

- Menambah paket ke ISO = menambah paket ke semua instalasi baru.
- Paket khusus live (Calamares) tetap ikut terpasang tapi konfigurasinya dihapus di `cleanup-live`.
- `/etc/pacman.conf` sudah bersih dari repo lokal build sebelum squashfs dibuat.

## 6. Skrip bantuan (`/usr/local/bin`)

| Skrip | Dipanggil oleh | Fungsi |
|---|---|---|
| `ambaos-postinstall` | `finalize` (Calamares), manual `sudo ambaos-postinstall` | kunci root, enable layanan, ufw (ENABLED=yes), zram, sysctl, blacklist pcspkr, folder kerja, Flathub (di sistem jadi), `--yay` untuk memasang `yay` |
| `ambaos-installer` | ikon *Pasang AmbaOS* + autostart live | jalankan Calamares sebagai root dengan variabel tampilan diteruskan |
| `ambaos-askpass` | `sudo -A` (dipanggil yay) | dialog kata sandi zenity untuk pemasangan paket AUR dari GUI |
| `ambaos-welcome` | autostart login pertama + menu aplikasi | GUI zenity: update, aplikasi tambahan, firewall, info, doctor, panduan |
| `ambaos-extras` | `ambaos-welcome` | checklist aplikasi → pacman / flatpak / AUR |
| `ambaos-update` | manual / welcome | `pacman -Syu` + `flatpak update` + `yay -Syu` |
| `ambaos-info` | manual / welcome | ringkasan sistem |
| `ambaos-doctor` | manual / welcome | pemeriksaan masalah umum |

Semua skrip memakai bash + utilitas standar (zenity untuk GUI) — tidak ada dependensi Python khusus.
Paket `zenity` masuk `packages.x86_64` karena tidak ikut terpasang oleh grup `gnome`.

## 7. Kalau ingin men-debug build

```bash
# lihat log build
tail -f /tmp/ambaos-build/iso-build.log

# isi squashfs tanpa memboot ISO (di container privileged)
unsquashfs -l out/ambaos-*.iso      # tidak bisa langsung; ekstrak dulu ISO-nya
xorriso -osirrox on -indev out/ambaos-*.iso -extract /ambaos /tmp/iso-extract
unsquashfs -d /tmp/rootfs /tmp/iso-extract/ambaos/x86_64/airootfs.sfs
chroot /tmp/rootfs /bin/bash
```

Di dalam chroot itu bisa dicek: `cat /etc/os-release`, `ls /etc/calamares`, `grep liveuser /etc/passwd`,
`ls /usr/share/gnome-shell/extensions`, `cat /etc/skel/.bashrc`, `dconf dump /`.

## 8. Kenapa paket Calamares di-build sendiri?

Paket `calamares` sudah tidak ada di repo resmi Arch (`core`/`extra`). Alternatifnya memakai repo distro lain
(mencampur repo = risiko) atau AUR. AmbaOS memilih AUR dan mem-build-nya sekali di container `archlinux:latest`
(`makepkg -s --noconfirm --nocheck`), lalu hasilnya disimpan di `repo/` dan dipakai lewat repo lokal
`[ambaos-local]` saat build ISO. Paket hasil build: `calamares 3.4.2-2` (Qt6, kpmcore, yaml-cpp, libpwquality).
