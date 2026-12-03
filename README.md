# cuda-samples snap recipe

The reference recipe for the `cuda-samples-prebuilt` snap and its
`cuda-runtime-libs` companion, used for Checkbox GPU testing
(OEMQA-6856). One platform = one config file; anyone can rebuild the
same snaps from this repo, on a plain machine with LXD (no GPU needed)
or on the target device itself.

Prebuilt snaps for internal testers are published by the companion CI
repo: `canonical/cuda-samples-prebuilt-snap-build`.

## Layout

| Path | What it is |
|---|---|
| `snap/snapcraft.yaml` | The samples snap recipe (hardware-validated on Jetson classic, Jetson Ubuntu Core, and GB300) |
| `provider-snap/snap/snapcraft.yaml` | The `cuda-runtime-libs` companion snap: shared CUDA toolkit runtime + pinned driver userspace, served over a content interface |
| `snap-local/` | The snap's runtime scripts (library setup, sandboxed runner) |
| `configs/*.env` | One file per platform build: base era, CUDA version, samples tag, GPU archs, toolkit repo, driver userspace package |
| `scripts/prepare-variant.sh` | Turns the reference recipe + one config into a buildable project under `build/<name>/` |
| `SNAP-README.md` | Tester instructions for the snap itself (install, rootless setup, run) |

## Config naming

A config name carries the platform, the Ubuntu era, and the versions it
pins: `<platform>-<era>-cuda<CUDA_VERSION>-samples<CUDA_SAMPLES_TAG>.env`,
for example `gb300-2404-cuda13.2-samples13.2.env`. One platform can then
hold several CUDA/samples pairings side by side, and testers see the
pairing in the artifact name without opening the file.

## Add a platform

1. Copy a file in `configs/` and set the values for your platform.
   For `CUDA_ARCHS`, look your GPU up in
   [`docs/cuda-arch-map.md`](docs/cuda-arch-map.md) (NVIDIA's
   official compute-capability list, snapshotted).
   The two rules that matter most, both learned from real failures:
   - the driver userspace package must come from the SAME source and
     version as your target fleet's kernel driver (Ubuntu archive vs
     NVIDIA repo vs L4T repo);
   - `SNAP_BASE` must match the target's Ubuntu era (core22 for
     22.04/L4T r36, core24 for 24.04).
2. Test locally on a machine of the target architecture with LXD:
   `bash scripts/prepare-variant.sh configs/<name>.env && cd build/<name> && snapcraft`
3. Add the config name to the build matrix in
   `canonical/cuda-samples-prebuilt-snap-build` and open a PR there.

## Build manually instead

`scripts/prepare-variant.sh` output also builds with
`snapcraft --destructive-mode` on a matching host (then the pinned
values are simply confirmed against the host). See `SNAP-README.md`
for the on-device path.

## Install and run a sample

Install the two snaps of one build and connect them (the snaps are
not in the store, so the installs are `--dangerous` and the
connections are manual):

```
sudo snap install --dangerous ./cuda-runtime-libs_*.snap
sudo snap install --dangerous ./cuda-samples-prebuilt_*.snap
sudo snap connect cuda-samples-prebuilt:cuda-runtime cuda-runtime-libs:cuda-runtime-libs
sudo snap connect cuda-samples-prebuilt:hardware-observe
```

Run a sample as a normal user, with no environment setup:

```
cuda-samples-prebuilt.run 1_Utilities deviceQuery
```

The form is `cuda-samples-prebuilt.run <category> <sample> [args]`,
with the category and sample names of the cuda-samples tree. This app
is the supported way to run a sample: the NVIDIA libraries are shipped
unmodified, and only the app puts them on the library path. Checkbox
runs the samples through the same app.

No root is needed when the user's session can open the GPU device
nodes. That is a property of the device image, not of the snap: the
user needs a seat0 session (for example autologin) and the NVIDIA
device nodes need the `uaccess` udev tag.

## License

The recipe, scripts and docs in this repository are BSD-3-Clause
(see `LICENSE`), the same license NVIDIA uses for the cuda-samples
source this recipe builds. A built snap additionally bundles the CUDA
toolkit runtime and the platform's NVIDIA driver userspace, which stay
under NVIDIA's own licenses: built snaps are for internal testing only
and are not redistributed from this repository.
