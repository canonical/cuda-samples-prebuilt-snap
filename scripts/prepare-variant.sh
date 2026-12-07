#!/bin/bash
# Generate the two snapcraft projects for one platform config.
# Usage: scripts/prepare-variant.sh configs/<name>.env
# Output: build/<name>/       the cuda-samples-prebuilt project
#         build/<name>-libs/  the cuda-runtime-libs provider project
#
# The recipes read everything from variant.env (the copied config)
# and the committed install scripts at build time; only the two
# values snapcraft requires as literal text - base: and the provider
# version: - are substituted here with envsubst.
set -eu
CONFIG="$1"
# shellcheck disable=SC1090
. "$CONFIG"
NAME=$(basename "$CONFIG" .env)
ROOT=$(cd "$(dirname "$0")/.." && pwd)

# Provider version tag from the FIRST driver package's pin
# (DRIVER_PKG may be a space-separated list); snap versions are
# capped at 32 characters.
FIRST_PKG=${DRIVER_PKG%% *}
DRIVER_VER=${FIRST_PKG#*=}
if [ "$DRIVER_VER" = "$FIRST_PKG" ]; then DRIVER_VER="unpinned"; fi
if [ "${DRIVER_METHOD:-}" = tar-extract ]; then
  DRIVER_VER=$(basename "$FIRST_PKG" .tgz); DRIVER_VER=${DRIVER_VER##*-}
fi
PROVIDER_VERSION=$(printf '%s-%s' "$CUDA_VERSION" "$DRIVER_VER" | cut -c1-32)
# The Mesa content snap of the base and the GLUT runtime package
# have a different name on each Ubuntu series.
case "$SNAP_BASE" in
  core22) GPU_PLUG=graphics-core22 GPU_PROVIDER=mesa-core22
          GLUT_PKG=freeglut3 ;;
  *)      GPU_PLUG="gpu-${SNAP_BASE#core}04"
          GPU_PROVIDER="mesa-${SNAP_BASE#core}04"
          GLUT_PKG=libglut3.12 ;;
esac
export SNAP_BASE PROVIDER_VERSION GPU_PLUG GPU_PROVIDER GLUT_PKG
VARS='SNAP_BASE|PROVIDER_VERSION|GPU_PLUG|GPU_PROVIDER|GLUT_PKG'

generate() {
  out="$1"
  template="$2"
  rm -rf "$out"
  mkdir -p "$out/snap" "$out/scripts"
  # shellcheck disable=SC2016
  envsubst "$(echo "$VARS" | sed 's/[A-Z_]*/${&}/g; s/|/ /g')" \
    < "$template" > "$out/snap/snapcraft.yaml"
  if grep -qE "\\\$\{($VARS)\}" "$out/snap/snapcraft.yaml"; then
    echo "unsubstituted placeholder left in $out/snap/snapcraft.yaml" >&2
    exit 1
  fi
  cp "$CONFIG" "$out/variant.env"
  cp "$ROOT"/scripts/install-*.sh "$out/scripts/"
  cp "$ROOT/scripts/test-runs.py" "$out/scripts/"
  chmod +x "$out"/scripts/*.sh
}

SAMPLES_OUT="$ROOT/build/$NAME"
generate "$SAMPLES_OUT" "$ROOT/snap/snapcraft.yaml"
cp -a "$ROOT/snap-local" "$SAMPLES_OUT/"
chmod +x "$SAMPLES_OUT"/snap-local/*.sh

LIBS_OUT="$ROOT/build/$NAME-libs"
generate "$LIBS_OUT" "$ROOT/provider-snap/snap/snapcraft.yaml"
if [ "${DRIVER_METHOD:-}" = tar-extract ]; then
  cp "$ROOT/vendor/$DRIVER_PKG" "$LIBS_OUT/"
fi

echo "Variants ready: $SAMPLES_OUT and $LIBS_OUT"
