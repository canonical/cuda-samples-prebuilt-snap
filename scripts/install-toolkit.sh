#!/bin/bash
# Install the CUDA toolkit inside a build container.
# Reads TOOLKIT_SETUP, TOOLKIT_REPO_RELEASE, TOOLKIT_PKG (variant.env).
# A destructive-mode host that already has nvcc is left alone.
set -eu
[ -x /usr/local/cuda/bin/nvcc ] && exit 0
case "$TOOLKIT_SETUP" in
jetson)
    apt-get update -qq
    apt-get install -y -qq wget ca-certificates gnupg
    wget -qO /etc/apt/trusted.gpg.d/jetson-ota.asc \
        https://repo.download.nvidia.com/jetson/jetson-ota-public.asc
    {
        echo "deb https://repo.download.nvidia.com/jetson/t234 $TOOLKIT_REPO_RELEASE main"
        echo "deb https://repo.download.nvidia.com/jetson/common $TOOLKIT_REPO_RELEASE main"
    } > /etc/apt/sources.list.d/nvidia-l4t.list
    apt-get update -qq
    apt-get install -y -qq "$TOOLKIT_PKG"
    ;;
sbsa|x86)
    if [ "$TOOLKIT_SETUP" = sbsa ]; then arch=sbsa; else arch=x86_64; fi
    apt-get update -qq
    apt-get install -y -qq wget ca-certificates
    cd /tmp
    wget -q "https://developer.download.nvidia.com/compute/cuda/repos/$TOOLKIT_REPO_RELEASE/$arch/cuda-keyring_1.1-1_all.deb"
    dpkg -i cuda-keyring_1.1-1_all.deb
    cd - >/dev/null
    apt-get update -qq
    apt-get install -y -qq "$TOOLKIT_PKG"
    ;;
*)
    echo "unknown TOOLKIT_SETUP '$TOOLKIT_SETUP'" >&2
    exit 1
    ;;
esac
