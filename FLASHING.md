# Flashing And First Boot

Build the image first:

```sh
make image
```

Flash the newest image to an SD card on macOS:

```sh
diskutil list
make flash DISK=/dev/diskN
```

Use the whole removable disk, not a partition like `/dev/diskNs1`. The script prints `diskutil info` and asks for confirmation before writing. To flash a specific image:

```sh
make flash DISK=/dev/diskN IMAGE=dist/catcam-rpi4-trixie-arm64-YYYYMMDD-abcdef0.img.xz
```

Verify the SD card against the image after flashing:

```sh
make verify DISK=/dev/diskN
```

This streams the compressed image through `pv`, compares the MBR/pre-BOOT bytes and the Linux root partition against the raw SD card device, then checks the BOOT partition mounts and contains the expected Raspberry Pi files and boot settings. The FAT BOOT partition is checked at file level because macOS may add `.Spotlight-V100` or `.fseventsd` after the card is inserted.

To verify against a specific image:

```sh
make verify DISK=/dev/diskN IMAGE=dist/catcam-rpi4-trixie-arm64-YYYYMMDD-abcdef0.img.xz
```

First boot checks:

```sh
ping <CATCAM_IPV4_ADDRESS>
ssh <CATCAM_USER>@<CATCAM_HOSTNAME>.local
ssh <CATCAM_USER>@<CATCAM_IPV4_ADDRESS>
systemctl is-active mediamtx
systemctl status mediamtx
mount | grep 'overlay on / '
findmnt /boot/firmware
```

Expected results:

- SSH accepts your key and rejects password login.
- `mediamtx` is active.
- `/` is an overlay filesystem.
- `/boot/firmware` is mounted read-only.

Safe shutdown test:

1. Press the button wired between GPIO3 and GND.
2. Wait for the ACT LED halt pattern and for ping/SSH to stop.
3. Remove power.

Power-loss resilience test:

1. Boot again.
2. Confirm the stream works.
3. Remove power without shutting down.
4. Reapply power and confirm the image still boots.
