#!/bin/sh
# Cross-environment builder for AIC8800 / AIC8800D80 kernel modules (gbOS86 / Linux / Android GKI).
# Works on standard Linux, NixOS shells, WSL2 on Windows, or inside Docker (e.g. gbos-kbuild on macOS/Windows).
#
# Usage:
#   KDIR=/path/to/kernel-build KVER=6.18.21-gbos-whl sh scripts/build-gbos.sh
#
# Optional env vars:
#   KDIR       Path to configured Linux/Android kernel build tree (default: /lib/modules/$(uname -r)/build)
#   KVER       Kernel version string for output layout (default: read from $KDIR/include/config/kernel.release or uname -r)
#   LLVM       Set LLVM=1 (and optionally CC=clang / CROSS_COMPILE=...) for Android/AOSP Clang kernels
#   ARCH       Target arch (default: x86_64)
#   OUT_DIR    Where to collect built .ko files (default: ./build/gbos-modules)
#   JOBS       Parallel jobs (default: nproc or 4)
#   FW_SUBDIR  If set (e.g. aic8800D80), also note flattening firmware for aic_load_fw

set -eu

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ARCH="${ARCH:-x86_64}"
KDIR="${KDIR:-/lib/modules/$(uname -r)/build}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 4)}"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/build/gbos-modules}"

if [ ! -d "$KDIR" ]; then
  echo "ERROR: Kernel build directory not found: $KDIR"
  echo "Set KDIR=/path/to/configured/kernel/build (must match the running gbOS86/Linux/Android kernel)."
  echo ""
  echo "Examples:"
  echo "  Linux:        KDIR=/lib/modules/\$(uname -r)/build sh scripts/build-gbos.sh"
  echo "  gbOS86/Clang: KDIR=/build/out KVER=6.18.21-gbos-whl LLVM=1 sh scripts/build-gbos.sh"
  echo "  Docker:       docker run --rm -v \"\$PWD:/src\" -w /src gbos-kbuild sh scripts/build-gbos.sh"
  exit 1
fi

if [ -z "${KVER:-}" ]; then
  if [ -f "$KDIR/include/config/kernel.release" ]; then
    KVER="$(cat "$KDIR/include/config/kernel.release")"
  else
    KVER="$(uname -r)"
  fi
fi

echo "==> Building AIC8800D80 modules"
echo "    REPO_ROOT = $REPO_ROOT"
echo "    KDIR      = $KDIR"
echo "    KVER      = $KVER"
echo "    ARCH      = $ARCH"
echo "    JOBS      = $JOBS"
echo "    LLVM      = ${LLVM:-unset}"

MAKE_ARGS="KDIR=$KDIR KVER=$KVER ARCH=$ARCH"
[ -n "${LLVM:-}" ] && MAKE_ARGS="$MAKE_ARGS LLVM=$LLVM"
[ -n "${CC:-}" ] && MAKE_ARGS="$MAKE_ARGS CC=$CC"
[ -n "${CROSS_COMPILE:-}" ] && MAKE_ARGS="$MAKE_ARGS CROSS_COMPILE=$CROSS_COMPILE"

# shellcheck disable=SC2086
make -C "$REPO_ROOT/drivers/aic8800" -j"$JOBS" $MAKE_ARGS

# Stage built .ko modules in the exact gbOS86 layout
WIFI_DST="$OUT_DIR/modules/lib/modules/$KVER/kernel/drivers/net/wireless/aic8800"
BT_DST="$OUT_DIR/modules/lib/modules/$KVER/kernel/drivers/bluetooth/aic8800"
mkdir -p "$WIFI_DST" "$BT_DST"

cp -f "$REPO_ROOT/drivers/aic8800/aic_load_fw/aic_load_fw.ko" "$WIFI_DST/"
cp -f "$REPO_ROOT/drivers/aic8800/aic8800_fdrv/aic8800_fdrv.ko" "$WIFI_DST/"
if [ -f "$REPO_ROOT/drivers/aic8800/aic_zlp_quirk/aic_zlp_quirk.ko" ]; then
  cp -f "$REPO_ROOT/drivers/aic8800/aic_zlp_quirk/aic_zlp_quirk.ko" "$BT_DST/"
fi

# Run depmod if available
if command -v depmod >/dev/null 2>&1; then
  depmod -b "$OUT_DIR/modules" "$KVER" || echo "WARN: depmod returned non-zero (run it on the target Linux env if needed)"
fi

echo ""
echo "==> Done! Built modules staged in: $OUT_DIR/modules/lib/modules/$KVER"
echo "    Next:"
echo "      1. Copy $OUT_DIR/modules/* into <GBOS_OR_GBOSSYS>/gbos/modules/"
echo "      2. Copy fw/aic8800* into <GBOS_OR_GBOSSYS>/gbos/firmware/ AND copy fw/aic8800D80/* to the top level of gbos/firmware/"
echo "      3. Patch or copy gbos/hwdetect.sh (and copy aic_eject if your dongle boots in mass-storage mode a69c:5721)"
