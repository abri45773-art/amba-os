# =====================================================================
#  AmbaOS - Makefile
# =====================================================================
SHELL := /bin/bash
OUT_DIR ?= $(CURDIR)/out

.PHONY: help check lint check-security iso iso-docker run run-bios clean

help:
	@echo "AmbaOS - perintah yang tersedia:"
	@echo "  make check          Cek nama paket ke repo resmi Arch"
	@echo "  make lint           ShellCheck + validasi YAML + cek keamanan (CI)"
	@echo "  make check-security Cek regresi hardening & konsistensi versi"
	@echo "  make iso-docker     Build ISO memakai Docker (host bebas OS)"
	@echo "  make iso            Build ISO di Arch Linux asli (perlu root)"
	@echo "  make run            Jalankan ISO terakhir di QEMU (UEFI)"
	@echo "  make run-bios       Jalankan ISO terakhir di QEMU (BIOS)"
	@echo "  make clean          Hapus hasil build (out/ dan work dir)"

check:
	./scripts/check-packages.sh

lint:
	./scripts/lint.sh

check-security:
	./scripts/check-security.sh

iso-docker:
	./scripts/build-iso-docker.sh

iso:
	sudo ./scripts/build-iso.sh

run:
	./scripts/run-qemu.sh --uefi

run-bios:
	./scripts/run-qemu.sh --bios

clean:
	@case "$(OUT_DIR)" in \
		/|.|..|"$(CURDIR)"|"$(HOME)"|/usr|/etc|/boot|/var|/bin|/sbin|/lib|/lib64) \
			echo "Menolak menghapus direktori berbahaya: OUT_DIR=$(OUT_DIR)" >&2; exit 1 ;; \
	esac
	rm -rf "$(OUT_DIR)" /tmp/ambaos-build/work /tmp/ambaos-test.qcow2
