# =====================================================================
#  AmbaOS - Makefile
# =====================================================================
SHELL := /bin/bash
OUT_DIR ?= $(CURDIR)/out

.PHONY: help check calamares iso iso-docker run clean

help:
	@echo "AmbaOS - perintah yang tersedia:"
	@echo "  make check        Cek nama paket ke repo resmi Arch"
	@echo "  make iso-docker   Build ISO memakai Docker (host bebas OS)"
	@echo "  make iso          Build ISO di Arch Linux asli (perlu root)"
	@echo "  make run          Jalankan ISO terakhir di QEMU (UEFI)"
	@echo "  make run-bios     Jalankan ISO terakhir di QEMU (BIOS)"
	@echo "  make clean        Hapus hasil build (out/ dan work dir)"

check:
	./scripts/check-packages.sh

iso-docker:
	./scripts/build-iso-docker.sh

iso:
	sudo ./scripts/build-iso.sh

run:
	./scripts/run-qemu.sh --uefi

run-bios:
	./scripts/run-qemu.sh --bios

clean:
	rm -rf "$(OUT_DIR)" /tmp/ambaos-build/work /tmp/ambaos-test.qcow2
