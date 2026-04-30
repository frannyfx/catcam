LIMA_INSTANCE ?= catcam
LIMA_WORKDIR ?= /workspaces/catcam
LIMA_IMAGE_URL ?= https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-arm64.qcow2
SITE_CONFIG ?= site/catcam.env
VM_SITE_CONFIG ?= .cache/site/catcam.env
IMAGE ?=
DISK ?=

.DEFAULT_GOAL := help

.PHONY: help vm vm-shell image check config-check clean distclean flash verify

help:
	@printf '%s\n' "Catcam image builder"
	@printf '%s\n' ""
	@printf '%s\n' "Targets:"
	@printf '%s\n' "  make vm            Start/provision the Lima build VM"
	@printf '%s\n' "  make image         Build and verify the image inside the VM"
	@printf '%s\n' "  make check         Run local static checks"
	@printf '%s\n' "  make config-check  Validate site/catcam.env"
	@printf '%s\n' "  make flash DISK=/dev/diskN [IMAGE=dist/file.img.xz]"
	@printf '%s\n' "  make verify DISK=/dev/diskN [IMAGE=dist/file.img.xz]"
	@printf '%s\n' "  make vm-shell      Open a shell in the build VM"
	@printf '%s\n' ""
	@printf '%s\n' "First run:"
	@printf '%s\n' "  brew bundle"
	@printf '%s\n' "  cp site/catcam.env.example site/catcam.env"
	@printf '%s\n' "  edit site/catcam.env"
	@printf '%s\n' "  make image"

vm:
	@bash scripts/prepare-site-config "$(SITE_CONFIG)" "$(VM_SITE_CONFIG)"
	@LIMA_INSTANCE="$(LIMA_INSTANCE)" LIMA_IMAGE_URL="$(LIMA_IMAGE_URL)" SITE_CONFIG="$(VM_SITE_CONFIG)" bash scripts/lima-start
	@limactl shell --workdir "$(LIMA_WORKDIR)" "$(LIMA_INSTANCE)" env SITE_CONFIG="$(VM_SITE_CONFIG)" bash scripts/vm-setup

vm-shell:
	@bash scripts/prepare-site-config "$(SITE_CONFIG)" "$(VM_SITE_CONFIG)"
	@LIMA_INSTANCE="$(LIMA_INSTANCE)" LIMA_IMAGE_URL="$(LIMA_IMAGE_URL)" SITE_CONFIG="$(VM_SITE_CONFIG)" bash scripts/lima-start
	@limactl shell --workdir "$(LIMA_WORKDIR)" "$(LIMA_INSTANCE)"

image: vm
	@limactl shell --workdir "$(LIMA_WORKDIR)" "$(LIMA_INSTANCE)" env SITE_CONFIG="$(VM_SITE_CONFIG)" bash scripts/build-image

check:
	@bash scripts/check

config-check:
	@bash scripts/validate-site-config site/catcam.env --check-key

clean:
	@rm -rf build dist .cache/lima
	@if [ -d .cache/rpi-image-gen ]; then rm -rf .cache/rpi-image-gen/work; fi

distclean: clean
	@rm -rf .cache

flash:
	@bash scripts/flash "$(DISK)" "$(IMAGE)"

verify:
	@bash scripts/verify-sd-card "$(DISK)" "$(IMAGE)"
