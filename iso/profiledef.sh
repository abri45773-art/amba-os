#!/usr/bin/env bash
# shellcheck disable=SC2034
# =====================================================================
#  AmbaOS - profil archiso
#  Ubah nilai di sini kalau ingin mengganti nama/versi distro.
# =====================================================================

iso_name="ambaos"
iso_label="AMBAOS_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="AmbaOS Project"
iso_application="AmbaOS Live & Installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="ambaos"
bootmodes=('bios.syslinux' 'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
# zstd level 8: kompresi cepat (~5-10 menit) dengan ukuran ISO yang wajar.
# Ganti ke '-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' kalau ingin ISO lebih kecil
# (tapi build bisa 5-10x lebih lama).
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '8' '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
# systemd.firstboot=0: matikan prompt "Please configure the system" (systemd-firstboot)
# yang muncul karena /etc/machine-id live = "uninitialized". Prompt itu akan
# bentrok dengan GDM di layar yang sama.
# Catatan: mkarchiso baru membaca kernel_params_<arch>, bukan kernel_params.
kernel_params_x86_64="systemd.firstboot=0"
file_permissions=(
  ["/etc/sudoers.d"]="0:0:750"
  ["/etc/sudoers.d/10-liveuser"]="0:0:440"
  ["/etc/polkit-1/rules.d/49-ambaos-live.rules"]="0:0:644"
  ["/etc/systemd/journald.conf.d"]="0:0:755"
  ["/root"]="0:0:750"
  ["/root/customize_airootfs.sh"]="0:0:755"
  ["/usr/local/bin/ambaos-welcome"]="0:0:755"
  ["/usr/local/bin/ambaos-postinstall"]="0:0:755"
  ["/usr/local/bin/ambaos-extras"]="0:0:755"
  ["/usr/local/bin/ambaos-update"]="0:0:755"
  ["/usr/local/bin/ambaos-info"]="0:0:755"
  ["/usr/local/bin/ambaos-doctor"]="0:0:755"
  ["/usr/local/bin/ambaos-installer"]="0:0:755"
  ["/usr/local/bin/ambaos-askpass"]="0:0:755"
)
