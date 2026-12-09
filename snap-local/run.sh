#!/bin/sh
# Run one prebuilt sample in a disposable sandbox.
# Usage: cuda-samples-prebuilt.run <samples-category> <sample> [args]
#
# Without [args] the sample runs as NVIDIA's own test runner
# (run_tests.py with test_args.json) runs it: once for each line that
# test-runs.txt has for the sample, with the arguments of that line.
# With [args] it runs once, with those arguments.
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
# cuda-samples >= v13.4 keeps the samples in cpp/, not Samples/.
sub=Samples
[ -d "$root/Samples" ] || sub=cpp
bin=""
for c in "$root/$sub/$cat/$name/$name" \
         "$root/bin/$(uname -m)/linux/release/$name" \
         "$root/build/$sub/$cat/$name/$name"; do
    if [ -f "$c" ] && [ -x "$c" ]; then
        bin="$c"
        break
    fi
done
if [ -z "$bin" ]; then
    echo "No built binary for $cat/$name" >&2
    exit 1
fi
# A graphics sample needs the Mesa content snap (the GL, EGL and
# Vulkan loaders are not in this snap). Say so, instead of the bare
# "error while loading shared libraries" of the loader.
if ! ls "$SNAP"/gpu/bin/*-provider-wrapper >/dev/null 2>&1 \
   && grep -q -a -E 'lib(GL|GLX|EGL|OpenGL|vulkan)\.so' "$bin"; then
    meta="$SNAP/meta/snap.yaml"
    provider=$(sed -n 's/^ *default-provider: *//p' "$meta" | head -1)
    plug=$(grep -B3 "default-provider: *$provider" "$meta" \
        | sed -n 's/^  \([a-z0-9-]*\):$/\1/p' | tail -1)
    echo "$name needs graphics libraries, and the $provider snap is not" >&2
    echo "connected to this snap. Install and connect it:" >&2
    echo "  sudo snap install $provider" >&2
    echo "  sudo snap connect $SNAP_INSTANCE_NAME:$plug $provider" >&2
    exit 1
fi
runs="$root/test-runs.txt"
tab=$(printf '\t')
need=$(grep "^$name$tab!gpus " "$runs" 2>/dev/null | cut -d' ' -f2)
have=0
for node in /dev/nvidia[0-9]*; do
    [ -e "$node" ] && have=$((have + 1))
done
if [ "$#" -eq 0 ] && [ -n "$need" ] && [ "$have" -lt "$need" ]; then
    echo "$name is waived (not run): this sample needs $need NVIDIA GPUs" \
        "and this device has $have"
    exit 2
fi
if [ "$#" -eq 0 ] && grep -q "^$name$tab!skip " "$runs" 2>/dev/null; then
    # Exit code 2 is the "waived" code of cuda-samples.
    echo "$name is waived: $(grep "^$name$tab!skip " "$runs" | cut -d' ' -f2-)"
    echo "(give arguments to run it in your own way)"
    exit 2
fi
sbx=$(mktemp -d "${SNAP_USER_COMMON:-/tmp}/cuda-sample-XXXXXX")
trap 'rm -rf "$sbx"' EXIT INT TERM
mkdir -p "$sbx/$sub/$cat"
cp -a "$root/$sub/$cat/$name" "$sbx/$sub/$cat/"
# Samples find shared input files by climbing to <tree>/Common/data.
ln -s "$root/Common" "$sbx/Common"
bind=$(dirname "$bin")
if [ "$bind" != "$root/$sub/$cat/$name" ]; then
    # An out-of-source cmake build keeps runtime sidecars (kernel
    # .fatbin/.ptx files, nvrtc headers) beside the binary, and
    # sdkFindFilePath looks for them relative to the working
    # directory; carry them into the sandbox.
    for f in "$bind"/*; do
        base=$(basename "$f")
        [ "$base" = "CMakeFiles" ] && continue
        [ -e "$sbx/$sub/$cat/$name/$base" ] && continue
        cp -a "$f" "$sbx/$sub/$cat/$name/"
    done
fi
cd "$sbx/$sub/$cat/$name"
if [ "$#" -eq 0 ] && grep -q "^$name$tab" "$runs" 2>/dev/null; then
    grep "^$name$tab" "$runs" | grep -v "^$name$tab!" | cut -f2- \
        > "$sbx/runs"
    # A sample with a !gpus line only still gets its one plain run.
    [ -s "$sbx/runs" ] || echo > "$sbx/runs"
    while IFS= read -r run_args <&3; do
        echo "** $name $run_args"
        # The arguments of test_args.json have no spaces.
        # shellcheck disable=SC2086
        "$bin" $run_args || exit $?
    done 3< "$sbx/runs"
    exit 0
fi
"$bin" "$@"
