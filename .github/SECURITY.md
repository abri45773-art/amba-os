# Kebijakan Keamanan AmbaOS

## Versi yang didukung

| Versi | Status dukungan |
|---|---|
| 2.0.x (terbaru) | ✅ Perbaikan keamanan diterbitkan |
| 1.0 | ❌ Hanya catatan perubahan; silakan naik ke 2.0 |

## Melaporkan kerentanan

Jangan membuka issue publik untuk kerentanan keamanan. Gunakan
**GitHub Private Vulnerability Reporting**:

<https://github.com/abri45773-art/amba-os/security/advisories/new>

Sertakan sebisa mungkin: versi/tag yang terdampak, langkah reproduksi,
dampak (mis. instalasi terpasang vs. sesi live), dan saran perbaikan bila ada.
Tim pengelola akan mengonfirmasi penerimaan laporan dan mengoordinasikan
perbaikan + pengumuman rilis. Mohon beri waktu yang wajar sebelum
pengungkapan publik sampai perbaikan tersedia.

> Catatan: sesi **live** AmbaOS memang memakai autologin `liveuser` dengan
> `sudo`/`pkexec` tanpa password agar installer mudah dipakai. Itu hanya
> berlaku selama ISO live berjalan dan dihapus oleh installer dari sistem
> terpasang. Laporan yang relevan adalah bila jejaknya **tersisa di sistem
> terpasang**, atau bila ada jalur yang menembus ke sistem terpasang.

## Cakupan hardening v2.0 (ringkas)

- Tanda tangan paket & database pacman wajib (`DatabaseRequired`) di sistem terpasang.
- Akun root terkunci; semua admin lewat `sudo`. Password pengguna minimal 8 karakter (pwquality).
- Firewall `ufw` aktif secara bawaan (tolak masuk) termasuk di sesi live.
- Grup `docker` (setara root) tidak lagi ditambahkan otomatis.
- `scripts/check-security.sh` + CI mencegah regresi kebijakan di atas.
- Detail lengkap ada di `CHANGELOG.md`.
