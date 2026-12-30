#!/usr/bin/env bash
# =====================================================================
#  check-security.sh - cek regresi hardening AmbaOS v2.0 (level sumber).
#  Gagal (exit 1) bila ada kebijakan keamanan yang longgar kembali,
#  string versi tidak konsisten, atau pola berbahaya muncul lagi.
#  Dipakai oleh scripts/lint.sh dan CI GitHub.
# =====================================================================
set -uo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR" || exit 1

FAILURES=0
ok()   { printf '  [ OK ] %s\n' "$*"; }
fail() { printf '  [FAIL] %s\n' "$*"; FAILURES=$((FAILURES + 1)); }

echo "== AmbaOS check-security =="

# --- 1. Konsistensi versi -----------------------------------------------
VERSION_FILE="iso/airootfs/usr/share/ambaos/VERSION"
VER="$(tr -d '[:space:]' <"$VERSION_FILE" 2>/dev/null || true)"
if [[ "$VER" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]; then
    ok "file VERSION terisi: $VER"
else
    fail "file VERSION kosong/rusak: '$VER'"
    VER="__invalid__"
fi

expect_contains() { # <berkas> <teks literal> <keterangan>
    if grep -qF -- "$2" "$1" 2>/dev/null; then
        ok "$3"
    else
        fail "$3 (tidak ditemukan di $1: $2)"
    fi
}

expect_contains "iso/airootfs/etc/calamares/branding/ambaos/branding.desc" \
    "versionedName:       \"AmbaOS $VER\"" "branding Calamares = AmbaOS $VER"
expect_contains "iso/airootfs/usr/share/ambaos/overlay/usr/lib/os-release" \
    "PRETTY_NAME=\"AmbaOS $VER (Arch Linux)\"" "os-release PRETTY_NAME = AmbaOS $VER"
expect_contains "iso/airootfs/usr/share/ambaos/overlay/usr/lib/os-release" \
    "VERSION_ID=$VER" "os-release VERSION_ID = $VER"
expect_contains "iso/airootfs/usr/local/bin/ambaos-welcome" \
    "<b>AmbaOS $VER</b>" "dialog Tentang = AmbaOS $VER"
expect_contains "iso/airootfs/root/customize_airootfs.sh" \
    "/usr/share/ambaos/VERSION" "customize membaca IMAGE_VERSION dari file VERSION"

# --- 2. Kata sandi & pengguna -------------------------------------------
USERS_CONF="iso/airootfs/etc/calamares/modules/users.conf"
expect_contains "$USERS_CONF" "allowWeakPasswords: false" "Calamares menolak password lemah"
MINLEN="$(awk -F: '/minLength/{gsub(/[[:space:]]/, "", $2); print $2}' "$USERS_CONF")"
if [[ "$MINLEN" =~ ^[0-9]+$ ]] && (( MINLEN >= 8 )); then
    ok "Calamares minLength >= 8 ($MINLEN)"
else
    fail "Calamares minLength < 8 atau tidak terbaca: '$MINLEN'"
fi
if grep -Eq '^[[:space:]]*-[[:space:]]+(name:[[:space:]]+docker|docker([[:space:]]|$))' "$USERS_CONF"; then
    fail "grup docker masih ditambahkan otomatis oleh Calamares"
else
    ok "Calamares tidak menambahkan grup docker otomatis"
fi

PWQ="iso/airootfs/usr/share/ambaos/overlay/etc/security/pwquality.conf"
if [[ -f "$PWQ" ]]; then
    PW_MINLEN="$(awk -F= '/^minlen/{gsub(/[[:space:]]/, "", $2); print $2}' "$PWQ")"
    if [[ "$PW_MINLEN" =~ ^[0-9]+$ ]] && (( PW_MINLEN >= 8 )); then
        ok "pwquality minlen >= 8 ($PW_MINLEN)"
    else
        fail "pwquality minlen < 8 atau tidak terbaca: '$PW_MINLEN'"
    fi
else
    fail "berkas pwquality.conf tidak ada ($PWQ)"
fi

for f in iso/airootfs/root/customize_airootfs.sh iso/airootfs/usr/local/bin/ambaos-postinstall; do
    expect_contains "$f" "usermod -L root" "root dikunci di $f"
done

# --- 3. pacman: kelonggaran HANYA saat build -----------------------------
CUSTOMIZE="iso/airootfs/root/customize_airootfs.sh"
expect_contains "$CUSTOMIZE" "SigLevel = Required DatabaseRequired" \
    "customize menaikkan SigLevel sistem terpasang ke DatabaseRequired"
expect_contains "$CUSTOMIZE" "LocalFileSigLevel = Required" \
    "customize menaikkan LocalFileSigLevel sistem terpasang ke Required"
LOCAL_BLOCK="$(awk '/# >>> ambaos-local/,/# <<< ambaos-local/' iso/pacman.conf)"
OUTSIDE_BLOCK="$(grep -vF 'TrustAll' iso/pacman.conf | grep -c 'TrustAll' || true)"
if [[ "$LOCAL_BLOCK" == *"TrustAll"* && "$OUTSIDE_BLOCK" == "0" ]] \
   && [[ "$(grep -c 'TrustAll' iso/pacman.conf)" == "1" ]]; then
    ok "TrustAll hanya di blok repo lokal build (dihapus dari sistem terpasang)"
else
    fail "TrustAll pacman muncul di luar blok ambaos-local (atau hilang dari bloknya)"
fi

# --- 4. Tidak ada sudo lancuk di luar sesi live -------------------------
# Diizinkan HANYA: sudoers liveuser (dihapus installer) dan baris builder
# di container build Docker (container sekali pakai). ambaos-doctor &
# skrip ini sendiri menyebut polanya untuk pemeriksaan - dikecualikan.
NOPASSWD_HITS="$(grep -RIn 'NOPASSWD' iso/airootfs/etc scripts iso/airootfs/usr/local/bin \
    --exclude='ambaos-doctor' --exclude='check-security.sh' 2>/dev/null || true)"
BAD_NOPASSWD=0
if [[ -n "$NOPASSWD_HITS" ]]; then
    while IFS= read -r line; do
        case "$line" in
            iso/airootfs/etc/sudoers.d/10-liveuser:*|scripts/build-iso-docker.sh:*) ;;
            *) printf '  [FAIL] NOPASSWD tak terduga: %s\n' "$line"; BAD_NOPASSWD=1 ;;
        esac
    done <<<"$NOPASSWD_HITS"
fi
if (( BAD_NOPASSWD == 0 )); then
    ok "NOPASSWD hanya pada sudoers live & builder Docker sekali pakai"
else
    fail "ditemukan NOPASSWD di luar allowlist live/build (lihat baris FAIL di atas)"
fi

# --- 5. Tidak ada curl | shell dari jaringan ----------------------------
CURL_PIPE="$(grep -REn 'curl[^|#]*\|[[:space:]]*(sudo[[:space:]]+)?(bash|sh)([[:space:]]|$)' \
    scripts iso/airootfs --exclude='check-security.sh' 2>/dev/null || true)"
if [[ -z "$CURL_PIPE" ]]; then
    ok "tidak ada pola curl | bash/sh"
else
    fail "ditemukan pola curl | shell:\n$CURL_PIPE"
fi

# --- 6. sysctl hardening -------------------------------------------------
SYSCTL="iso/airootfs/etc/sysctl.d/99-ambaos-dev.conf"
for key in kernel.kptr_restrict kernel.dmesg_restrict kernel.unprivileged_bpf_disabled \
           fs.protected_regular net.ipv4.conf.all.accept_redirects \
           net.ipv4.tcp_syncookies; do
    if grep -q "^$key = " "$SYSCTL"; then
        ok "sysctl $key terpasang"
    else
        fail "sysctl $key tidak ada di $SYSCTL"
    fi
done

# --- 7. Firewall, SSH, journal, layar kunci ------------------------------
expect_contains "$CUSTOMIZE" "ufw.service" "ufw di-enable pada sesi live (customize)"
expect_contains "iso/airootfs/usr/local/bin/ambaos-postinstall" "ENABLED=yes" \
    "postinstall menyalakan ufw (ENABLED=yes)"
expect_contains "iso/airootfs/etc/calamares/modules/services-systemd.conf" '"ufw"' \
    "Calamares meng-enable layanan ufw"
expect_contains "iso/airootfs/usr/share/ambaos/overlay/etc/ssh/sshd_config.d/10-ambaos-hardening.conf" \
    "PermitRootLogin no" "sshd: PermitRootLogin no"
expect_contains "iso/airootfs/etc/systemd/journald.conf.d/99-ambaos.conf" \
    "SystemMaxUse=" "journald dibatasi ukurannya"
expect_contains "iso/airootfs/etc/dconf/db/local.d/00-ambaos" \
    "lock-enabled=true" "layar GNOME mengunci otomatis"

# --- 8. Grup docker tidak otomatis ---------------------------------------
DOCKER_AUTO=0
for f in "$USERS_CONF" "$CUSTOMIZE" iso/airootfs/usr/local/bin/ambaos-postinstall; do
    if grep -qF 'usermod -aG docker' "$f" 2>/dev/null; then
        printf '  [FAIL] penambahan otomatis ke grup docker di %s\n' "$f"
        DOCKER_AUTO=1
    fi
done
if (( DOCKER_AUTO == 0 )); then
    ok "tidak ada penambahan otomatis ke grup docker di installer/postinstall"
else
    fail "grup docker (setara root) masih ditambahkan otomatis"
fi

# --- 9. Daftar paket bersih ----------------------------------------------
PKG_FILE="iso/packages.x86_64"
DUPES="$(grep -vE '^[[:space:]]*(#|$)' "$PKG_FILE" | sort | uniq -d)"
if [[ -z "$DUPES" ]]; then
    ok "tidak ada paket duplikat di packages.x86_64"
else
    fail "paket duplikat: $DUPES"
fi
if grep -Eq '^[[:space:]]+#' "$PKG_FILE"; then
    fail "ada komentar ber-indent di packages.x86_64 (parser lama salah baca)"
else
    ok "tidak ada komentar ber-indent di packages.x86_64"
fi

echo
if (( FAILURES > 0 )); then
    echo "check-security: $FAILURES pemeriksaan GAGAL."
    exit 1
fi
echo "check-security: semua pemeriksaan lulus (AmbaOS $VER)."
