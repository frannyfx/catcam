# AGENTS.md

This repo builds a Raspberry Pi 4 image for the catcam project. Treat it as infrastructure for a physical device: prefer explicit pins, repeatable builds, and boring shell over clever automation.

## Core Workflow

- Run `make check` before and after changes.
- Build images with `make image`; this runs inside the Lima VM.
- Do not run `apt update`, `apt full-upgrade`, or package installs on the live Pi as a normal maintenance workflow. Update `versions.lock`, rebuild, and reflash instead.
- Do not commit `site/catcam.env`; use `site/catcam.env.example` as the public template.
- Do not put private keys, passwords, tokens, or Wi-Fi secrets in this repo.

## Important Files

- `versions.lock` pins `rpi-image-gen`, Raspberry Pi OS family, and MediaMTX.
- `catcam/config/catcam.yaml` is the rpi-image-gen entry config.
- `catcam/layer/catcam.yaml` installs catcam packages and runtime configuration.
- `catcam/layer/catcam.rootfs-overlay/` contains static files copied into the image.
- `catcam/image/catcam-rpios/` is a tiny custom image layout based on upstream `image-rpios`, with `/boot/firmware` mounted read-only.
- `scripts/build-image` is the main Linux-side build driver.
- `scripts/configure-apt-mirrors` generates catcam apt source files under `.cache/catcam/apt` before each build.
- `scripts/prepare-site-config` copies only the configured public SSH key into `.cache/ssh/` and rewrites `.cache/site/catcam.env` for VM use.
- `scripts/verify-image` inspects a finished image with libguestfs.
- `scripts/verify-systemd-unit` checks the MediaMTX unit with a temporary systemd root.

## MediaMTX

The MediaMTX config lives at:

```text
catcam/layer/catcam.rootfs-overlay/usr/local/etc/mediamtx.yml
```

When replacing it with the real config, keep the path `/usr/local/etc/mediamtx.yml` unless the systemd service is updated at the same time. The service expects:

```text
/usr/local/bin/mediamtx /usr/local/etc/mediamtx.yml
```

## SD Card Protection

The image is designed around:

- `overlayroot=tmpfs` in `/boot/firmware/cmdline.txt`.
- `overlayroot` installed in the target rootfs.
- `/boot/firmware` mounted `ro` in `/etc/fstab`.
- volatile journald storage.

Avoid adding services that write continuously to disk. If persistent logs or recordings become required, add a separate writable data device or partition rather than weakening the read-only OS.

## Networking

Static Ethernet config comes from `site/catcam.env` and is rendered into a NetworkManager keyfile during the image build. Keep the selected address outside the router's DHCP pool.

The user-facing `site/catcam.env` may point at a macOS SSH public key path. Do not mount the user's whole `~/.ssh` directory into Lima; keep using `scripts/prepare-site-config` so only the public key copy is visible in the VM.

Do not add Wi-Fi secrets unless the user explicitly asks for Wi-Fi support. This camera is expected to run on Ethernet.

## Mirrors

Build-time apt mirrors also come from `site/catcam.env`. The defaults prefer the official UK Debian package mirror, Debian's security CDN, and the official Raspberry Pi archive. Keep mirror changes explicit and documented because they affect both the build VM and the target image bootstrap.

## Shutdown Hardware

GPIO shutdown is configured with:

```text
dtoverlay=gpio-shutdown
```

This uses GPIO3 by default. The expected wiring is a momentary button between physical pins 5 and 6.

## Editing Rules

- Keep shell scripts POSIX-ish where practical, but Bash is allowed for build scripts.
- Use `shellcheck` if available, but do not require it for basic repo checks.
- Keep generated artifacts under `.cache/`, `build/`, or `dist/`.
- Inside Lima, keep `rpi-image-gen` and its `work/` directory on the VM-native disk, normally `~/.cache/catcam/rpi-image-gen`. Do not put Linux chroot work under the macOS-mounted repo; mmdebstrap cannot reliably extract root-owned files there.
- If you change image layout behavior, update `FLASHING.md` and the checks in `scripts/verify-image`.
