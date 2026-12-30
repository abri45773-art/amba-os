#!/usr/bin/env bash
# =====================================================================
#  Uji ISO AmbaOS di QEMU. Disarankan untuk mencoba sebelum membakar
#  ke USB. Tanpa /dev/kvm otomatis memakai emulasi TCG (lambat).
#
#  Pemakaian:
#    ./scripts/run-qemu.sh [--uefi] [--bios] [--disk ukuran_GB] [--headless]
#  Default: UEFI, RAM 4G, 4 vCPU, disk kosong 24G.
# =====================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MODE="uefi"
DISK_GB=24
RAM=4096
CPUS=4
HEADLESS=0

usage() {
    cat <<'EOF'
run-qemu.sh - uji ISO AmbaOS di QEMU

  --uefi            boot UEFI (bawaan)
  --bios            boot BIOS/Legacy
  --disk <GB>       ukuran disk virtual baru dalam GiB (bawaan 24)
  --headless        tanpa jendela grafis (output serial di terminal)
  -h, --help        tampilkan bantuan ini
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --uefi) MODE="uefi"; shift ;;
        --bios) MODE="bios"; shift ;;
        --disk)
            if [[ $# -lt 2 || ! "${2:-}" =~ ^[0-9]+$ || "${2}" -lt 1 ]]; then
                echo "--disk butuh ukuran bilangan bulat positif (GiB), contoh: --disk 24" >&2
                exit 2
            fi
            DISK_GB="$2"; shift 2 ;;
        --headless) HEADLESS=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Opsi tidak dikenal: $1" >&2; usage >&2; exit 1 ;;
    esac
done

if [[ -z "${ISO:-}" ]]; then
    shopt -s nullglob
    isos=("$ROOT_DIR"/out/*.iso)
    [[ ${#isos[@]} -gt 0 ]] || { echo "ISO tidak ditemukan. Jalankan build dulu (out/*.iso)." >&2; exit 1; }
    # Pilih ISO terbaru dalam bash murni (tanpa mem-parsing output `ls`,
    # aman untuk nama berkas dengan spasi).
    ISO=""
    for candidate in "${isos[@]}"; do
        if [[ -z "$ISO" || "$candidate" -nt "$ISO" ]]; then
            ISO="$candidate"
        fi
    done
fi
[[ -f "$ISO" ]] || { echo "ISO tidak ditemukan: $ISO" >&2; exit 1; }
command -v qemu-system-x86_64 >/dev/null || { echo "Pasang qemu-desktop dulu." >&2; exit 1; }

DISK="${DISK:-/tmp/ambaos-test.qcow2}"
if [[ ! -f "$DISK" ]]; then
    qemu-img create -f qcow2 "$DISK" "${DISK_GB}G" >/dev/null
fi

ARGS=(
    -smp "$CPUS" -m "$RAM"
    -drive "file=$ISO,media=cdrom,readonly=on"
    -drive "file=$DISK,format=qcow2,if=virtio"
    -boot d
    -device qemu-xhci -device usb-tablet
    -nic "user,model=virtio-net-pci"
)

# Akselerasi: KVM kalau tersedia, kalau tidak TCG (lebih lambat tapi jalan).
if [[ -e /dev/kvm && -r /dev/kvm && -w /dev/kvm ]]; then
    ARGS+=(-enable-kvm -cpu host)
else
    echo "Catatan: /dev/kvm tidak tersedia - memakai emulasi TCG (lambat)." >&2
    ARGS+=(-accel "tcg,thread=multi" -cpu max)
fi

# Tampilan: GTK kalau ada sesi grafis, kalau tidak serial di terminal.
if [[ $HEADLESS -eq 1 || ( -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ) ]]; then
    ARGS+=(-display none -serial mon:stdio)
else
    ARGS+=(-device virtio-vga -display gtk)
fi

VARS_TMP=""
cleanup_vars() {
    if [[ -n "${VARS_TMP:-}" && -f "$VARS_TMP" ]]; then
        rm -f "$VARS_TMP"
    fi
}
trap cleanup_vars EXIT

if [[ "$MODE" == "uefi" ]]; then
    UEFI_OK=0
    # Pasangan OVMF_CODE + OVMF_VARS (vars disalin agar bisa ditulis).
    for pair in \
        "/usr/share/edk2/x64/OVMF_CODE.4m.fd:/usr/share/edk2/x64/OVMF_VARS.4m.fd" \
        "/usr/share/edk2/x64/OVMF_CODE.fd:/usr/share/edk2/x64/OVMF_VARS.fd" \
        "/usr/share/edk2-ovmf/x64/OVMF_CODE.fd:/usr/share/edk2-ovmf/x64/OVMF_VARS.fd"; do
        code="${pair%%:*}"; vars="${pair##*:}"
        if [[ -f "$code" && -f "$vars" ]]; then
            VARS_TMP="$(mktemp /tmp/ambaos-ovmf-vars.XXXXXX.fd)"
            cp -f "$vars" "$VARS_TMP"
            ARGS+=(-drive "if=pflash,format=raw,readonly=on,file=$code"
                   -drive "if=pflash,format=raw,file=$VARS_TMP")
            UEFI_OK=1
            break
        fi
    done
    # OVMF gabungan (code+vars dalam satu file).
    if [[ $UEFI_OK -eq 0 && -f /usr/share/ovmf/OVMF.fd ]]; then
        ARGS+=(-bios /usr/share/ovmf/OVMF.fd)
        UEFI_OK=1
    fi
    if [[ $UEFI_OK -eq 0 ]]; then
        echo "Peringatan: firmware OVMF tidak ditemukan; QEMU memakai BIOS." >&2
    fi
fi

echo "Menjalankan QEMU ($MODE) dengan $ISO ..."
qemu-system-x86_64 "${ARGS[@]}"
