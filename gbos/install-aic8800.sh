#!/bin/sh
# Install prebuilt AIC8800 / AIC8800D80 modules, firmware, and aic_eject into a mounted gbOS86 partition.
# Usage (Linux / NixOS / live USB):
#   sudo sh gbos/install-aic8800.sh /path/to/mounted/GBOS_or_GBOSSYS
# Example:
#   sudo sh gbos/install-aic8800.sh /mnt/gbossys

set -eu

TARGET="${1:-}"
if [ -z "$TARGET" ] || [ ! -d "$TARGET/gbos" ]; then
  echo "Usage: $0 /path/to/mounted/GBOS_or_GBOSSYS"
  echo "Make sure the target folder contains a 'gbos/' directory."
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PKG_ROOT="$(cd "$SCRIPT_DIR/.." 2>/dev/null && pwd || echo "$SCRIPT_DIR")"
KVER="${KVER:-6.18.21-gbos-whl}"
G="$TARGET/gbos"

echo "==> Installing AIC8800D80 driver payload into $G (kernel: $KVER)"

# 1. Copy compiled .ko modules (if present in release layout)
if [ -d "$PKG_ROOT/modules/lib/modules/$KVER" ]; then
  mkdir -p "$G/modules/lib/modules/$KVER"
  cp -rf "$PKG_ROOT/modules/lib/modules/$KVER/." "$G/modules/lib/modules/$KVER/"
  echo "  [ok] copied kernel modules into $G/modules/lib/modules/$KVER"
else
  echo "  [skip] no prebuilt modules folder found at $PKG_ROOT/modules/lib/modules/$KVER"
fi

# 2. Copy aic_eject helper (ejects USB mass-storage mode a69c:5721..572f)
if [ -f "$PKG_ROOT/aic_eject" ]; then
  cp -f "$PKG_ROOT/aic_eject" "$G/aic_eject"
  chmod +x "$G/aic_eject" 2>/dev/null || true
  echo "  [ok] copied aic_eject"
fi

# 3. Copy firmware into BOTH subfolders (for aic8800_fdrv) AND top-level firmware/ (for aic_load_fw)
FW_SRC=""
if [ -d "$PKG_ROOT/firmware" ]; then
  FW_SRC="$PKG_ROOT/firmware"
elif [ -d "$PKG_ROOT/fw" ]; then
  FW_SRC="$PKG_ROOT/fw"
fi

if [ -n "$FW_SRC" ]; then
  mkdir -p "$G/firmware"
  cp -rf "$FW_SRC/." "$G/firmware/"
  for sub in aic8800 aic8800D80; do
    if [ -d "$G/firmware/$sub" ]; then
      cp -f "$G/firmware/$sub/"* "$G/firmware/"
    fi
  done
  echo "  [ok] copied firmware (subfolders + top-level flattened copies for aic_load_fw)"
fi

# 4. Remind about depmod + hwdetect.sh
echo ""
echo "==> Almost done!"
echo "  1. Replace or patch $G/hwdetect.sh using:"
echo "       gbos/hwdetect.aic8800.patch  (recommended for newer gbOS86 builds)"
echo "       or copy gbos/hwdetect.sh if you're on the matching gbOS86 release."
echo "  2. Regenerate module dependencies if you added new .ko files (on Linux):"
echo "       sudo depmod -b $G/modules $KVER"
echo "  3. If you use a USB stick AND an internal dual-boot install, apply this to both."
echo "  4. Reboot into gbOS86 and check gbos/logs/boot-N/hwdetect.txt for wifi=wlan0 and bt=hci0."
