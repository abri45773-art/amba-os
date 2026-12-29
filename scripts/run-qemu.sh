#!/usr/bin/env bash
# =====================================================================
#  Uji ISO AmbaOS di QEMU (KVM). Disarankan untuk mencoba sebelum
#  membakar ke USB.
#
#  Pemakaian:
#    ./scripts/run-qemu.sh [--uefi] [--bios] [--disk ukuran_GB]
#  Default: UEFI, RAM 4G, 4 vCPU, disk kosong 24G.
# =====================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${ISO:-$(ls -1t "$ROOT_DIR"/out/*.iso 2>/dev/null | head -1)}"
MODE="uefi"
DISK_GB=24
RAM=4096
CPUS=4

while [[ $# -gt 0 ]]; do
    case "$1" in
        --uefi) MODE="uefi"; shift ;;
        --bios) MODE="bios"; shift ;;
        --disk) DISK_GB="$2"; shift 2 ;;
        -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
        *) echo "Opsi tidak dikenal: $1"; exit 1 ;;
    esac
done

[[ -f "$ISO" ]] || { echo "ISO tidak ditemukan. Jalankan build dulu (out/*.iso)."; exit 1; }
command -v qemu-system-x86_64 >/dev/null || { echo "Pasang qemu-desktop dulu."; exit 1; }

DISK="${DISK:-/tmp/ambaos-test.qcow2}"
if [[ ! -f "$DISK" ]]; then
    qemu-img create -f qcow2 "$DISK" "${DISK_GB}G" >/dev/null
fi

ARGS=(
    -enable-kvm -cpu host -smp "$CPUS" -m "$RAM"
    -drive "file=$ISO,media=cdrom,readonly=on"
    -drive "file=$DISK,format=qcow2,if=virtio"
    -boot d
    -device virtio-vga-gl -display gtk,gl=on
    -device qemu-xhci -device usb-tablet
    -nic user,model=virtio-net-pci
)

if [[ "$MODE" == "uefi" ]]; then
    for fw in /usr/share/edk2/x64/OVMF_CODE.4m.fd /usr/share/ovmf/OVMF.fd /usr/share/edk2-ovmf/x64/OVMF_CODE.fd; do
        if [[ -f "$fw" ]]; then ARGS+=(-drive "if=pflash,format=raw,readonly=on,file=$fw"); break; fi
    done
fi

echo "Menjalankan QEMU ($MODE) dengan $ISO ..."
qemu-system-x86_64 "${ARGS[@]}"
