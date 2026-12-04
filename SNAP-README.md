# cuda-samples-prebuilt — reference snap recipe

Build a snap with a prebuilt NVIDIA cuda-samples tree that matches
YOUR device. One recipe for every platform: Jetson/Tegra, GB300
(Grace), and x86 PCs with an NVIDIA GPU. The Checkbox CUDA test suite
finds the snap automatically and runs the same test plan as on a
plain classic tree.

## Why build it yourself

The sample binaries depend on your GPU architecture and CUDA version.
Choose a file under `configs/` for your target platform. It selects
the Ubuntu base, CUDA toolkit, samples tag, GPU architectures, and
driver packages. The driver packages must match the source and exact
version of the target's kernel driver.

## Build both snaps

Use Snapcraft with LXD on a machine with the target CPU architecture.
The builder can run without a GPU. For example, to build the GB300
variant on arm64, run these commands from the repository root:

```bash
variant=gb300-2404-cuda13.2-samples13.2
bash scripts/prepare-variant.sh "configs/$variant.env"
(cd "build/$variant" && snapcraft --use-lxd)
(cd "build/$variant-libs" && snapcraft --use-lxd)
```

(The graphics content plug is only used on Ubuntu Core, where a
graphics content snap provides the CUDA libraries. On classic the
libraries come from the host driver through snapd, and the plug just
stays unconnected. Era naming: the 22.04 era uses the
`graphics-core22` interface with target `$SNAP/graphics`; the 24.04
era uses `gpu-2404` with target `$SNAP/gpu` - for a core24 build
aimed at an Ubuntu Core 24 device, rename the plug accordingly. The
snap's library setup script already understands both conventions.)

The samples snap is written to `build/<variant>/`. Its version records
the cuda-samples release and CUDA toolkit version. The companion
`cuda-runtime-libs` snap is written to `build/<variant>-libs/`.

To build directly on an Ubuntu classic machine instead, use
`snapcraft --destructive-mode` in each generated directory. Match the
builder's Ubuntu release to the configured snap base (22.04 for
`core22`, 24.04 for `core24`).

## Install

Two snaps: the samples tree (`cuda-samples-prebuilt`) and the shared
CUDA libraries (`cuda-runtime-libs`, one build per platform). The
samples snap contains no libraries of its own - like the classic
system tools, it uses libraries from outside: the system's (classic
checkbox path), a graphics content snap's, or the companion snap's.

```bash
# Ubuntu Core or classic:
sudo snap install --dangerous ./cuda-runtime-libs_*.snap
sudo snap install --dangerous ./cuda-samples-prebuilt_*.snap
sudo snap connect cuda-samples-prebuilt:cuda-runtime \
    cuda-runtime-libs:cuda-runtime-libs
sudo snap connect cuda-samples-prebuilt:opengl
sudo snap connect cuda-samples-prebuilt:hardware-observe
sudo snap connect cuda-samples-prebuilt:shm-memmap
sudo snap connect cuda-samples-prebuilt:network-bind
sudo snap connect cuda-samples-prebuilt:network
# Ubuntu Core with a graphics content snap (for example Jetson) -
# the graphics snap then provides the driver libraries:
sudo snap connect cuda-samples-prebuilt:graphics-core22 \
    nvidia-tegra-runtime:graphics-core22
```

If the run app cannot find driver libraries it prints which snap to
install and connect instead of a loader error.

## Rootless setup (required)

The samples must run without root. Give the test user access to the
GPU device nodes with udev rules that add the `uaccess` TAG, plus an
autologin seat for that user:

- Jetson/Tegra: follow the OEMQA-6849 recipe
  (`/etc/udev/rules.d/99-tegra-uaccess.rules` for `nvmap`,
  `nvhost-*`, the `nvidia-gpu-v2` subsystems, and camera nodes).
- GB300 / x86: the same pattern for the NVIDIA nodes
  (`/dev/nvidia*`, `/dev/nvidiactl`, `/dev/nvidia-uvm`).

After adding the rules: reload udev, trigger, and make sure the test
user has a seat (autologin on tty1). A `+` in `ls -la /dev/nvmap`
(or `/dev/nvidiactl`) shows the ACL is active.

## Run

Two ways, both rootless:

1. The `run` app (works with today's checkbox snaps):

   ```bash
   cuda-samples-prebuilt.run 1_Utilities deviceQuery
   ```

   Each sample runs in a disposable sandbox under the user's snap
   folder, so samples that write output files work and the snap
   stays unmodified.

2. The content slot (for strictly confined consumers): a snap with a
   matching `cuda-samples-tree` content plug sees the tree inside its
   own namespace and can execute the binaries directly.

The Checkbox suite (test plan `cuda-samples-automated`) discovers the
tree at `/snap/cuda-samples-prebuilt/current/cuda-samples` by itself —
no configuration needed.
