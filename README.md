# Catcam Image Builder

This repo builds a flashable Raspberry Pi 4 cat camera image from Raspberry Pi OS Lite 64-bit Trixie with:

- FFmpeg installed from apt during image build.
- MediaMTX pinned and installed at `/usr/local/bin/mediamtx`.
- `/usr/local/etc/mediamtx.yml` included in the image.
- A systemd service that starts MediaMTX after the network is online and restarts it on failure.
- SSH key-only access.
- Static Ethernet via NetworkManager.
- GPIO3 shutdown button support.
- Overlay root filesystem and read-only boot partition to protect the SD card.

The Mac drives the workflow, but the actual image build runs inside an arm64 Lima Linux VM. This keeps the image build close to Raspberry Pi's supported `rpi-image-gen` environment.

## First Run

```sh
brew bundle
cp site/catcam.env.example site/catcam.env
$EDITOR site/catcam.env
make image
```

The image artifact lands in `dist/` as:

```text
catcam-rpi4-trixie-arm64-<date>-<gitsha>.img.xz
catcam-rpi4-trixie-arm64-<date>-<gitsha>.img.xz.sha256
```

If the working tree has no commit yet, the artifact name uses `uncommitted` instead of a git SHA.

## Repo Layout

```text
AGENTS.md                  Notes for future coding agents
Brewfile                   macOS host dependencies
FLASHING.md                Flashing and first-boot checklist
Makefile                   Main user interface
versions.lock              Pinned upstream versions and checksums
lima/catcam.yaml           Lima VM template
scripts/                   Build, validation, flash, and image-inspection helpers
site/catcam.env.example    Public template for local static IP and SSH settings
catcam/config/             rpi-image-gen entry config
catcam/layer/              Catcam runtime layer and rootfs overlay
catcam/image/              Custom Raspberry Pi OS image layout
```

## Commands

```sh
make check
```

Runs local scaffold checks. This does not build an image and is safe on macOS.

```sh
make vm
```

Starts the Lima VM and installs Linux-side build dependencies, including `rpi-image-gen` dependencies and `libguestfs-tools`.

```sh
make image
```

Builds the image in the VM, verifies the raw image with `guestfish`, compresses it with `xz`, and writes a SHA256 file. The heavy `rpi-image-gen` checkout and chroot work directory live on the VM's native disk at `~/.cache/catcam/rpi-image-gen`, not inside the macOS-mounted repo.

```sh
make verify DISK=/dev/diskN
```

Checks a flashed SD card against the selected `.img.xz` artifact. This is read-only: it byte-compares the MBR/pre-BOOT area and Linux root partition, then checks BOOT at file level so harmless macOS FAT metadata does not cause a false failure.

```sh
make clean
```

Removes generated build output while leaving downloaded/cloned dependencies mostly intact.

```sh
make distclean
```

Removes all generated and cached files.

## Mirrors And Slow Downloads

Package downloads use the mirrors in `site/catcam.env`:

- `CATCAM_DEBIAN_MIRROR` defaults to `http://ftp.uk.debian.org/debian`.
- `CATCAM_DEBIAN_SECURITY_MIRROR` defaults to `http://deb.debian.org/debian-security`.
- `CATCAM_RPI_MIRROR` defaults to `http://archive.raspberrypi.com/debian`.

These are applied in two places: the Lima build VM's own apt sources, and the catcam-owned `rpi-image-gen` base layers used while bootstrapping the Pi image. That means the mirror choice affects both VM setup and the actual image build.

The Lima base VM image is a separate download from Debian cloud images. Override it only when you have a trusted compatible qcow2 URL:

```sh
make vm LIMA_IMAGE_URL="$TRUSTED_DEBIAN_QCOW2_URL"
```

## Configuration

`site/catcam.env` is intentionally ignored by git. It contains site-specific network and SSH details:

- `CATCAM_HOSTNAME`
- `CATCAM_USER`
- `CATCAM_SSH_PUBKEY`
- `CATCAM_IPV4_CIDR`
- `CATCAM_GATEWAY`
- `CATCAM_DNS`
- `CATCAM_DEBIAN_MIRROR`
- `CATCAM_DEBIAN_SECURITY_MIRROR`
- `CATCAM_RPI_MIRROR`

Validate it with:

```sh
make config-check
```

When `make vm` or `make image` runs, the public SSH key named by `CATCAM_SSH_PUBKEY` is copied into `.cache/ssh/`, and an ignored VM-facing config is written to `.cache/site/catcam.env`. This lets `site/catcam.env` use your normal macOS key path without mounting your whole `~/.ssh` directory into Lima.

## Update Model

Build inputs are pinned in `versions.lock`. Updating the camera means updating pins, rebuilding, and reflashing. The live camera should not need `apt update`, `apt full-upgrade`, or package installs.

Current pins:

- `rpi-image-gen`: `v2.5.0`
- MediaMTX: `v1.18.1`
- MediaMTX asset: `mediamtx_v1.18.1_linux_arm64.tar.gz`

## Hardware Shutdown

Wire a momentary button between physical pins 5 and 6:

- pin 5: GPIO3
- pin 6: GND

Pressing the button sends a kernel power-key event handled by systemd, giving you a clean shutdown even if SSH is wedged. GPIO3 can also wake a halted Pi 4 while power remains connected.

## Files To Replace Later

Place your real MediaMTX config at:

```text
catcam/layer/catcam.rootfs-overlay/usr/local/etc/mediamtx.yml
```

The current default publishes `/dev/video0` as the `camera` path.

## Acceptance Checklist

After flashing and booting, the target state is:

- The Pi responds at the static IP in `site/catcam.env`.
- `ssh CATCAM_USER@CATCAM_HOSTNAME.local` works with the configured key.
- SSH password auth is rejected.
- `systemctl is-active mediamtx` prints `active`.
- `mount | grep 'overlay on / '` shows root is running from an overlay.
- `findmnt /boot/firmware` shows the boot partition mounted read-only.
- Pressing the GPIO3 button causes a clean shutdown.

## References

- Raspberry Pi `rpi-image-gen`: https://github.com/raspberrypi/rpi-image-gen
- Raspberry Pi OS downloads: https://www.raspberrypi.com/software/operating-systems/
- Raspberry Pi overlay filesystem docs: https://www.raspberrypi.com/documentation/computers/configuration.html
- Raspberry Pi GPIO shutdown overlay reference: https://raw.githubusercontent.com/raspberrypi/linux/rpi-6.12.y/arch/arm/boot/dts/overlays/README
- MediaMTX install docs: https://mediamtx.org/docs/kickoff/install
- MediaMTX start-on-boot docs: https://mediamtx.org/docs/features/start-on-boot
