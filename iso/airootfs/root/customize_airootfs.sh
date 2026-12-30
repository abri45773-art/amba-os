#!/usr/bin/env bash
# =====================================================================
#  Dijalankan mkarchiso DI DALAM chroot airootfs saat build ISO.
#  Jangan dijalankan manual di sistem yang sedang dipakai.
# =====================================================================
set -euo pipefail

echo "==> [AmbaOS] customize_airootfs: mulai"

# --- 0. Terapkan overlay -----------------------------------------------
# File yang namanya sama dengan file milik paket resmi (os-release, hosts,
# locale.gen, gdm/custom.conf, reflector.conf, skel .bashrc/.bash_profile)
# tidak bisa ditaruh langsung di airootfs karena pacstrap akan menolak
# ("exists in filesystem"). Jadi disimpan di /usr/share/ambaos/overlay
# lalu disalin ke tempatnya sekarang (setelah pacstrap selesai).
if [[ -d /usr/share/ambaos/overlay ]]; then
    cp -a /usr/share/ambaos/overlay/. /
    # Versi dibaca dari satu sumber: /usr/share/ambaos/VERSION
    # (scripts/check-security.sh memastikan semua string versi lain cocok).
    IMAGE_VERSION="$(cat /usr/share/ambaos/VERSION 2>/dev/null || echo 2.0)"
    printf 'IMAGE_ID=ambaos\nIMAGE_VERSION=%s\n' "$IMAGE_VERSION" >> /usr/lib/os-release
    rm -rf /usr/share/ambaos/overlay
fi

# --- 1. Bangkitkan locale (id_ID + en_US) -----------------------------
locale-gen || echo "PERINGATAN: locale-gen gagal (locale akan jatuh ke C/en_US)"

# --- 2. Keyring pacman -------------------------------------------------
pacman-key --init || true
pacman-key --populate archlinux || true

# Akun root dikunci: tidak ada login password root sama sekali.
# Semua aksi admin lewat sudo sebagai pengguna biasa (grup wheel).
# Calamares juga diatur setRootPassword:false, ini lapis kedua yang
# berlaku juga untuk jalur archinstall/manual.
usermod -L root || true

# --- 3. Hapus repo build lokal dari pacman.conf ------------------------
# (paket calamares sudah terpasang; repo file:///ambaos-repo tidak ada
#  di sistem live/terpasang sehingga harus dibuang)
sed -i '/# >>> ambaos-local/,/# <<< ambaos-local/d' /etc/pacman.conf

# Sistem terpasang/live TIDAK boleh mewarisi kelonggaran build:
# tanda tangan paket DAN database repo wajib valid.
sed -i 's/^SigLevel.*/SigLevel = Required DatabaseRequired/' /etc/pacman.conf
sed -i 's/^LocalFileSigLevel.*/LocalFileSigLevel = Required/' /etc/pacman.conf

# --- 4. Pengguna live ---------------------------------------------------
if ! id liveuser >/dev/null 2>&1; then
    useradd -m -c "AmbaOS Live" -s /bin/bash \
        -G wheel,audio,video,storage,lp,optical,scanner,network,input,power,rfkill,users \
        liveuser
fi
# Password live yang mudah diingat (hanya untuk ISO live).
echo 'liveuser:liveuser' | chpasswd

# Salin skel (dotfiles AmbaOS) ke home liveuser
cp -a /etc/skel/. /home/liveuser/
chown -R liveuser:liveuser /home/liveuser

# --- 5. Autostart installer grafis di sesi live -------------------------
install -d -o liveuser -g liveuser /home/liveuser/.config/autostart
install -o liveuser -g liveuser -m 0644 \
    /usr/share/ambaos/live/ambaos-installer.desktop \
    /home/liveuser/.config/autostart/ambaos-installer.desktop

# --- 6. Terapkan default GNOME (dconf) ----------------------------------
dconf update

# --- 7. Layanan yang aktif ----------------------------------------------
for unit in NetworkManager.service gdm.service bluetooth.service cups.service \
            fstrim.timer systemd-timesyncd.service power-profiles-daemon.service \
            fwupd-refresh.timer ufw.service; do
    systemctl enable "$unit" 2>/dev/null || echo "   (lewati $unit)"
done

# Firewall aktif juga di sesi live (liveuser punya sudo tanpa password,
# jadi live tidak boleh terbuka penuh ke jaringan).
sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf 2>/dev/null || true

# --- 8. Initramfs: hanya preset 'default' (tanpa fallback) --------------
# Fallback image berukuran besar dan tidak perlu untuk ext4.
for preset in /etc/mkinitcpio.d/*.preset; do
    [[ -e "$preset" ]] || continue
    sed -i "s/^PRESETS=.*/PRESETS=('default')/" "$preset"
done

# --- 9. Rapikan sisa build ----------------------------------------------
chmod 0755 /usr/local/bin/ambaos-* 2>/dev/null || true
rm -rf /var/cache/pacman/pkg/* /var/lib/pacman/sync/* /root/.cache 2>/dev/null || true

echo "==> [AmbaOS] customize_airootfs: selesai"
