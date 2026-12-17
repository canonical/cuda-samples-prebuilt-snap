# vendor/ — driver userspace tarballs (not committed)

A config with `DRIVER_METHOD=tar-extract` expects its `DRIVER_PKG`
tarball in this directory when `scripts/prepare-variant.sh` runs.
The tarball holds the target fleet's exact NVIDIA driver userspace
libraries and is NEVER committed (size and NVIDIA license).

Two ways to produce it, byte-identical to the fleet:

1. From a fleet device whose driver comes as a kernel-snap component
   (for example Ubuntu Core 26 with `iot-kernel+nvidia-595-erd-user`):

   ```bash
   ssh <device> 'cd /snap/<kernel>/components/mnt/nvidia-<ver>-<branch>-user/<rev>/usr/lib/<arch>-linux-gnu && tar czf - .' \
     > vendor/driver-userspace-<version>.tgz
   ```

2. Without a device, from the store, pinning the fleet's kernel
   revision so the userspace matches the loaded module:

   ```bash
   snap download <kernel>+nvidia-<ver>-<branch>-user --channel=<fleet channel> --revision=<fleet rev>
   unsquashfs -d comp <kernel>+nvidia-*-user_*.comp
   tar -C comp/usr/lib/<arch>-linux-gnu -czf vendor/driver-userspace-<version>.tgz .
   ```

The pairing rule still applies: the tarball's driver version must
equal the kernel module version the fleet runs (`nvidia-smi` or
`cat /proc/driver/nvidia/version` on the device).
