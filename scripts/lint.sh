#!/usr/bin/env bash
# =====================================================================
#  lint.sh - gerbang kualitas sumber AmbaOS (dipakai CI GitHub):
#  1. bash -n        semua skrip harus lolos sintaks
#  2. shellcheck     level warning (harus bersih)
#  3. YAML           semua konfigurasi Calamares + workflow harus valid
#  4. .desktop       Exec absolut harus menunjuk berkas yang ada di tree
#  5. check-security regresi hardening & konsistensi versi
# =====================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

SHELL_FILES=(
    scripts/build-iso-docker.sh
    scripts/build-iso.sh
    scripts/check-packages.sh
    scripts/check-security.sh
    scripts/lint.sh
    scripts/make-iso-v2-from-v1.sh
    scripts/run-qemu.sh
    iso/profiledef.sh
    iso/airootfs/root/customize_airootfs.sh
    iso/airootfs/usr/local/bin/ambaos-askpass
    iso/airootfs/usr/local/bin/ambaos-doctor
    iso/airootfs/usr/local/bin/ambaos-extras
    iso/airootfs/usr/local/bin/ambaos-info
    iso/airootfs/usr/local/bin/ambaos-installer
    iso/airootfs/usr/local/bin/ambaos-postinstall
    iso/airootfs/usr/local/bin/ambaos-update
    iso/airootfs/usr/local/bin/ambaos-welcome
)

echo "==> [1/5] bash -n (sintaks)..."
for f in "${SHELL_FILES[@]}"; do
    bash -n "$f"
done
echo "    OK: ${#SHELL_FILES[@]} berkas"

echo "==> [2/5] shellcheck (warning)..."
if ! command -v shellcheck >/dev/null 2>&1; then
    echo "    shellcheck tidak terpasang. Pasang dulu (CI memasangnya otomatis):" >&2
    echo "    Arch: sudo pacman -S shellcheck | Debian/Ubuntu: sudo apt install shellcheck" >&2
    exit 1
fi
shellcheck -S warning "${SHELL_FILES[@]}"
echo "    OK: bersih"

echo "==> [3/5] validasi YAML (Calamares + GitHub)..."
python3 - "$ROOT_DIR" <<'PY'
import glob, pathlib, sys
try:
    import yaml
except ImportError:
    print("    PyYAML tidak terpasang (CI: pip install pyyaml / apt: python3-yaml)", file=sys.stderr)
    sys.exit(1)

root = pathlib.Path(sys.argv[1])
files = sorted(glob.glob(str(root / "iso/airootfs/etc/calamares/**/*.conf"), recursive=True))
files += sorted(glob.glob(str(root / ".github/workflows/*.yml")))
files += sorted(glob.glob(str(root / ".github/workflows/*.yaml")))
bad = 0
for f in files:
    try:
        with open(f) as fh:
            list(yaml.safe_load_all(fh))
    except Exception as e:  # yaml.YAMLError dan kawanannya
        print(f"    YAML RUSAK: {f}: {e}", file=sys.stderr)
        bad += 1
print(f"    OK: {len(files)} berkas YAML valid")
sys.exit(1 if bad else 0)
PY

echo "==> [4/5] berkas .desktop (Exec absolut harus ada di tree)..."
desktop_bad=0
for desktop in iso/airootfs/usr/share/applications/*.desktop \
               iso/airootfs/usr/share/ambaos/live/*.desktop; do
    [[ -e "$desktop" ]] || continue
    exec_cmd="$(sed -n 's/^Exec=//p' "$desktop" | head -n 1 | awk '{print $1}')"
    case "$exec_cmd" in
        /*)
            if [[ ! -e "iso/airootfs$exec_cmd" ]]; then
                echo "    Exec menunjuk berkas yang tidak ada: $desktop -> $exec_cmd" >&2
                desktop_bad=1
            fi
            ;;
    esac
done
(( desktop_bad == 0 )) || exit 1
echo "    OK"

echo "==> [5/5] check-security..."
./scripts/check-security.sh

echo
echo "lint selesai: semua gerbang lulus."
