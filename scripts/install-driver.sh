#!/bin/bash
# Install or extract the target platform's pinned NVIDIA driver
# userspace inside a build container. Reads DRIVER_METHOD and
# DRIVER_PKG (variant.env); DRIVER_PKG may be a space-separated
# pinned list. The pins must match the target fleet's exact driver
# build - a mismatched userspace fails at run time with "driver
# version insufficient".
set -eu
case "$DRIVER_METHOD" in
apt)
    apt-get update -qq || true
    # shellcheck disable=SC2086
    apt-get install -y -qq $DRIVER_PKG
    ;;
tar-extract)
    # DRIVER_PKG = a tarball of the fleet's exact driver userspace libs
    # (e.g. an iot-kernel nvidia-*-user component's lib dir), staged by
    # prepare-variant.sh next to variant.env.
    mkdir -p /usr/lib/x86_64-linux-gnu
    tar xzf "$CRAFT_PROJECT_DIR/$DRIVER_PKG" -C /usr/lib/x86_64-linux-gnu
    ;;
l4t-extract)
    # Extract without maintainer scripts (they probe Tegra hardware
    # a build container does not expose). nvidia-l4t-cuda ships
    # libcuda; nvidia-l4t-core ships the nvrm base runtime libcuda
    # links.
    cd /tmp
    # shellcheck disable=SC2086
    apt-get download $DRIVER_PKG
    for d in /tmp/*.deb; do dpkg -x "$d" /; done
    cd - >/dev/null
    ;;
*)
    echo "unknown DRIVER_METHOD '$DRIVER_METHOD'" >&2
    exit 1
    ;;
esac
