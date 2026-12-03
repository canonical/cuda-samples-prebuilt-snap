#!/bin/sh
# Run one prebuilt sample in a disposable sandbox.
# Usage: cuda-samples-prebuilt.run <samples-category> <sample> [args]
#
# The sandbox mirrors the tree layout under SNAP_USER_COMMON: the
# sample's folder is a writable copy (some samples write output
# files) and Common is a symlink for the shared input data. The snap
# itself stays read-only and untouched.
set -e
if [ "$#" -lt 2 ]; then
    echo "usage: run <samples-category> <sample> [args]" >&2
    exit 2
fi
cat="$1"
name="$2"
shift 2
root="$SNAP/cuda-samples"
bin=""
for c in "$root/Samples/$cat/$name/$name" \
         "$root/bin/$(uname -m)/linux/release/$name" \
         "$root/build/Samples/$cat/$name/$name"; do
    if [ -f "$c" ] && [ -x "$c" ]; then
        bin="$c"
        break
    fi
done
if [ -z "$bin" ]; then
    echo "No built binary for $cat/$name" >&2
    exit 1
fi
sbx=$(mktemp -d "${SNAP_USER_COMMON:-/tmp}/cuda-sample-XXXXXX")
trap 'rm -rf "$sbx"' EXIT INT TERM
mkdir -p "$sbx/Samples/$cat"
cp -a "$root/Samples/$cat/$name" "$sbx/Samples/$cat/"
# Samples find shared input files by climbing to <tree>/Common/data.
ln -s "$root/Common" "$sbx/Common"
bind=$(dirname "$bin")
if [ "$bind" != "$root/Samples/$cat/$name" ]; then
    # An out-of-source cmake build keeps runtime sidecars (kernel
    # .fatbin/.ptx files, nvrtc headers) beside the binary, and
    # sdkFindFilePath looks for them relative to the working
    # directory; carry them into the sandbox.
    for f in "$bind"/*; do
        base=$(basename "$f")
        [ "$base" = "CMakeFiles" ] && continue
        [ -e "$sbx/Samples/$cat/$name/$base" ] && continue
        cp -a "$f" "$sbx/Samples/$cat/$name/"
    done
fi
cd "$sbx/Samples/$cat/$name"
"$bin" "$@"
