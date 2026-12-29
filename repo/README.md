# repo/

Tempat paket lokal untuk repo pacman `[ambaos-local]` (mis. `calamares-*.pkg.tar.zst` dari AUR).

Berkas `*.pkg.tar.zst` **tidak** disimpan di Git. `scripts/build-iso.sh` dan
`scripts/build-iso-docker.sh` akan membangun paket Calamares dari AUR secara otomatis bila belum ada
di direktori ini, lalu menaruhnya di sini.
