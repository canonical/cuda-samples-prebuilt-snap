#!/bin/sh
# Make the CUDA toolkit and driver libraries visible to the sample
# binaries. The binaries carry a RUNPATH to $SNAP/cuda-runtime/lib
# (the cuda-runtime-libs content mount) for their direct needs; the
# path set here serves the loads the NVIDIA libraries do themselves.
# Driver libraries, in preference order:
# - a graphics content snap (Ubuntu Core Jetson): its own wrapper
#   knows best - defer to it completely
# - the cuda-runtime-libs provider's driver/ dir (pinned to the
#   target fleet's kernel driver build)
# - /var/lib/snapd/lib/gl: host driver exposed by snapd's opengl
#   interface on platforms where that works
# The toolkit libraries load their siblings themselves (libcublas ->
# libcublasLt, libnvrtc -> libnvrtc-builtins) and ship without a
# RUNPATH; they are not modified, so their directory goes on the
# path first, before any driver source below takes over.
if [ -d "$SNAP/cuda-runtime/lib" ]; then
    LD_LIBRARY_PATH="$SNAP/cuda-runtime/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export LD_LIBRARY_PATH
fi
# The Mesa content snap of the base, when it is connected: its own
# wrapper adds Mesa and the GL/EGL/Vulkan loaders, and the host
# NVIDIA graphics driver that snapd's opengl interface gives. The
# pinned driver directory goes first, so libcuda still comes from it.
gpu_wrapper=""
for w in "$SNAP"/gpu/bin/*-provider-wrapper; do
    [ -x "$w" ] && gpu_wrapper="$w"
done
if [ -n "$gpu_wrapper" ]; then
    for d in "$SNAP"/cuda-runtime/driver "$SNAP"/cuda-runtime/driver/*; do
        [ -d "$d" ] && LD_LIBRARY_PATH="$d:$LD_LIBRARY_PATH"
    done
    export LD_LIBRARY_PATH
    exec "$gpu_wrapper" "$@"
fi
if [ -x "$SNAP/graphics/bin/graphics-core22-provider-wrapper" ]; then
    exec "$SNAP/graphics/bin/graphics-core22-provider-wrapper" "$@"
fi
if [ -x "$SNAP/gpu/bin/gpu-2404-wrapper" ]; then
    exec "$SNAP/gpu/bin/gpu-2404-wrapper" "$@"
fi
libs=""
for d in "$SNAP"/graphics/usr/lib/*/nvidia "$SNAP"/graphics/usr/lib/* \
         "$SNAP"/gpu/usr/lib/*/nvidia "$SNAP"/gpu/usr/lib/* \
         "$SNAP"/cuda-runtime/driver "$SNAP"/cuda-runtime/driver/* \
         /var/lib/snapd/lib/gl; do
    [ -d "$d" ] && libs="${libs:+$libs:}$d"
done
if [ -z "$libs" ]; then
    echo "No CUDA driver libraries are connected to this snap." >&2
    echo "Install the companion snap and connect it:" >&2
    echo "  sudo snap install --dangerous ./cuda-runtime-libs_*.snap" >&2
    echo "  sudo snap connect $SNAP_INSTANCE_NAME:cuda-runtime \\" >&2
    echo "      cuda-runtime-libs:cuda-runtime-libs" >&2
    echo "(or connect a graphics content snap, e.g. on Ubuntu Core:" >&2
    echo "  sudo snap connect $SNAP_INSTANCE_NAME:graphics-core22 \\" >&2
    echo "      nvidia-tegra-runtime:graphics-core22)" >&2
fi
LD_LIBRARY_PATH="${libs}${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH
exec "$@"
