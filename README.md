# gbos-x86-aic8800d80

AIC8800 / AIC8800D80 USB Wi-Fi 6 + Bluetooth driver package made to actually work on **GoogleBook OS (`gbOS86` / `gbos-x86`)**.

If your laptop's internal Wi-Fi slot is dead (like mine) or you just use one of those cheap **AIC8800D80** USB Wi-Fi 6 + Bluetooth dongles (`368b:8d81` / `a69c:5721`), this repo has:
- The full driver source (upstream [`shenmintao/aic8800d80`](https://github.com/shenmintao/aic8800d80) at commit `43db800`)
- Prebuilt `.ko` kernel modules for **`6.18.21-gbos-whl`** in the **Releases** tab
- The `aic_eject` helper binary (to kick the dongle out of fake CD-ROM / mass-storage mode)
- All firmware files laid out properly so both Wi-Fi **and** Bluetooth actually come up
- The exact `hwdetect.sh` patch (and drop-in script) for `gbOS86`
- The NixOS build expression I used (`nix/aic8800_1.nix`)

> **Why is this its own repo?**  
> Because `aic8800d80` is an out-of-tree driver that isn't shipped in mainline Linux or stock [`linuxkid473/gbos-x86`](https://github.com/linuxkid473/gbos-x86) yet. Putting it here lets anyone grab the binaries, rebuild for newer kernels, fork it, or help upstream it into `gbos-x86`.

---

## Tested Hardware

| Item | Details |
|---|---|
| Laptop | Lenovo IdeaPad 300-14ISK (`80Q6`, Core i5-6200U Skylake, HD Graphics 520) |
| Display | Upgraded 1600x900 eDP panel (`i915`) |
| OS / Kernel | GoogleBook OS (`gbOS86`) — `6.18.21-gbos-whl #66 SMP PREEMPT` |
| Dongle | AICSemi **AIC8800D80** USB Wi-Fi 6 + Bluetooth |
| USB IDs | `a69c:5721` (mass-storage mode) → `a69c:8d80` (bootloader) → `368b:8d81` (Wi-Fi + BT active) |
| Result | **Wi-Fi (`wlan0`) and Bluetooth (`hci0`) both work reliably** |

See [`docs/hwdetect-sample.txt`](docs/hwdetect-sample.txt) for a real boot log showing `wlan0`, `hci0`, `aic_load_fw`, `aic8800_fdrv`, `aic_zlp_quirk`, and `btusb` loaded cleanly.

---

## Why It Didn't Work Out of the Box (The Gotchas)

This tripped me up for a bit, so here's what's actually happening under the hood:

1. **Fake CD-ROM mode (`a69c:5721`):**  
   When the dongle plugs in, it pretends to be a USB drive (for the Windows driver installer). `gbos/aic_eject` ejects it so it switches to `a69c:8d80`.
2. **Firmware path quirk in `aic_load_fw.ko`:**  
   In `drivers/aic8800/aic_load_fw/aicbluetooth.c` (lines 320–335):
   - When `aic_fw_path` is **empty**, the driver looks in `/lib/firmware/aic8800D80/...`.
   - When you pass a custom path like `aic_fw_path=/gbos/gbos/firmware`, the driver skips the subfolder and opens **`/gbos/gbos/firmware/fw_patch_table_8800d80_u02.bin`** and **`/gbos/gbos/firmware/fmacfw_8800d80_u02.bin`** directly at the **top level**!
   - **Meanwhile**, `aic8800_fdrv.ko` still reads `/gbos/gbos/firmware/aic8800D80/aic_userconfig_8800d80.txt` **inside the subfolder**.
   - **Fix:** Put the firmware files in **both** `gbos/firmware/aic8800D80/` (and `aic8800/`) **and** copy them to the top level of `gbos/firmware/`.
3. **Bluetooth ZLP quirk (`aic_zlp_quirk.ko`):**  
   Standard `btusb` needs `aic_zlp_quirk.ko` attached for `368b:8d81` interface 0 so Bluetooth ACL packets don't stall. In `hwdetect.sh`, once `368b` shows up we load `btusb`, `aic_zlp_quirk`, and `aic8800_fdrv`.

In `dmesg`, a healthy boot looks like this:
```text
usb 1-1.3: New USB device found, idVendor=a69c, idProduct=5721
gbos-stage0: hwdetect: ejected AIC8800 mass-storage /dev/sdb (a69c:5721)
usb 1-1.3: New USB device found, idVendor=a69c, idProduct=8d80
aic_load_firmware :firmware path = /gbos/gbos/firmware/fw_patch_table_8800d80_u02.bin
### Upload fw_patch_table_8800d80_u02.bin fw_patch_table, size=1384
aic_load_firmware :firmware path = /gbos/gbos/firmware/fmacfw_8800d80_u02.bin
### Upload fmacfw_8800d80_u02.bin firmware, @ = 120000  size=358072
usb 1-1.3: New USB device found, idVendor=368b, idProduct=8d81
aic_zlp_quirk: attached USB submit fallback for device 368b:8d81 interface 0
AICWFDBG(LOGINFO) rwnx_load_firmware :firmware path = /gbos/gbos/firmware/aic8800D80/aic_userconfig_8800d80.txt
AICWFDBG(LOGINFO) New interface create wlan0
gbos-stage0: hwdetect: devices after 4s: wifi=wlan0  bt=hci0
```

---

## Quick Install (Prebuilt Binaries — Kernel `6.18.21-gbos-whl`)

If your `gbOS86` build is on kernel **`6.18.21-gbos-whl`**, you don't need to compile anything.

1. Download **`aic8800d80-gbos86-6.18.21-gbos-whl.zip`** (or `.tar.gz`) from the [Releases](https://github.com/ejhay26/gbos-x86-aic8800d80/releases) page and extract it.
2. Mount your `GBOS` (USB installer) or `GBOSSYS` (installed SSD) partition.
3. **Easy way (Linux / NixOS):**
   ```sh
   sudo sh install-aic8800.sh /mnt/gbossys
   ```
4. **Manual way (Windows or Linux):**
   - Copy the three `.ko` files into your `gbos/modules/` tree:
     - `gbos/modules/lib/modules/6.18.21-gbos-whl/kernel/drivers/net/wireless/aic8800/aic_load_fw.ko`
     - `gbos/modules/lib/modules/6.18.21-gbos-whl/kernel/drivers/net/wireless/aic8800/aic8800_fdrv.ko`
     - `gbos/modules/lib/modules/6.18.21-gbos-whl/kernel/drivers/bluetooth/aic8800/aic_zlp_quirk.ko`
   - Copy `aic_eject` to `gbos/aic_eject` (keep it executable on Linux).
   - Copy the contents of `firmware/` into `gbos/firmware/` (make sure the flattened files at the top level **and** the `aic8800/` + `aic8800D80/` subfolders are both there).
   - Apply `gbos/hwdetect.aic8800.patch` to your `gbos/hwdetect.sh` (or replace it if you're on the matching `gbOS86` version).
   - On Linux, regenerate module aliases/deps so `modprobe` sees the new `.ko` files:
     ```sh
     sudo depmod -b /mnt/gbossys/gbos/modules 6.18.21-gbos-whl
     ```
5. Reboot into GoogleBook OS with the dongle plugged in!

> **Tip:** Make sure `hwdetect.sh` keeps **Unix LF line endings** (`\n`, not Windows `\r\n`) if you edit it on Windows, or BusyBox `sh` will complain.

---

## What's Inside This Repo

| Path | What it is |
|---|---|
| `drivers/` | Full AIC8800 kernel module source (`aic_load_fw`, `aic8800_fdrv`, `aic_zlp_quirk`) from `shenmintao/aic8800d80` |
| `fw/` | Raw firmware files (`aic8800`, `aic8800D80`, `aic8800D80N`, `aic8800D80X2`, `aic8800DC`, `aic8800DLN`) |
| `gbos/hwdetect.aic8800.patch` | Clean diff showing the exact changes needed in `gbos-x86`'s `usb/hwdetect.sh` |
| `gbos/hwdetect.sh` | Ready-to-use patched `hwdetect.sh` from my working `gbOS86` build |
| `gbos/install-aic8800.sh` | Quick helper script (Linux / NixOS / WSL2) for installing a release bundle onto `GBOS` / `GBOSSYS` |
| `scripts/build-gbos.sh` | Standard non-Nix build script (works on Linux, Android/Clang GKI, WSL2, Docker on macOS/Windows, or NixOS shells) |
| `scripts/install-gbos.ps1` | Windows PowerShell helper script for installing a release bundle onto a mounted `GBOS` / `GBOSSYS` drive |
| `drivers/aic8800/Makefile`, `dkms.conf`, `install.sh` | Standard Linux / DKMS build & install files (no Nix required) |
| `aicrf_test/Android.mk` | Standard Android NDK/AOSP build file for the RF test tool |
| `nix/aic8800_1.nix` | Optional NixOS derivation referencing `shenmintao/aic8800d80` commit `43db800` |
| `docs/hwdetect-sample.txt` | Full verified `hwdetect.txt` output from a working boot |
| `UPSTREAM_README.md` | Original README from `shenmintao/aic8800d80` (standard Linux / DKMS instructions) |
| `LICENSE` | GNU GPL v2.0 |

---

## Building From Any Platform (Linux, NixOS, Android, macOS, Windows)

You do **not** need NixOS — all normal `Makefile`, `Kconfig`, `dkms.conf`, `install.sh`, and firmware files are included right alongside the optional `nix/aic8800_1.nix` file.

Because `.ko` kernel modules check `vermagic`, build them against the exact kernel build tree of your target OS (e.g. `6.18.21-gbos-whl` or whatever newer `gbOS86` kernel you run).

| Platform | How to build |
|---|---|
| **Linux** (Ubuntu, Fedora, Arch, etc.) | Run `KDIR=/path/to/kernel-build sh scripts/build-gbos.sh` (or `make -C drivers/aic8800` / `sudo ./install.sh` for your host distro) |
| **NixOS** | Use optional [`nix/aic8800_1.nix`](nix/aic8800_1.nix) or run `scripts/build-gbos.sh` inside a dev shell with kernel build deps |
| **Android / gbOS86 (GKI + Clang)** | Run `KDIR=/path/to/android-kernel-out KVER=<ver> LLVM=1 sh scripts/build-gbos.sh` (cross-compiles with `clang`; `aicrf_test/Android.mk` is also included) |
| **macOS** | Run `scripts/build-gbos.sh` inside Docker (`gbos-kbuild`) or a Linux VM — Linux `.ko` modules require a Linux kernel build tree |
| **Windows** | Build inside **WSL2** or **Docker Desktop** using `scripts/build-gbos.sh`; install prebuilt release files natively from PowerShell via `scripts/install-gbos.ps1 -TargetDrive D:` |

### Using `scripts/build-gbos.sh` (Recommended)
```sh
# Standard Linux / WSL2 / Docker (gbos-kbuild)
KDIR=/path/to/gbos-kernel-build KVER=6.18.21-gbos-whl sh scripts/build-gbos.sh

# Android / AOSP Clang kernel (like gbOS86)
KDIR=/path/to/gbos-kernel-build KVER=6.18.21-gbos-whl LLVM=1 sh scripts/build-gbos.sh

# From macOS / Windows via Docker Desktop
docker run --rm -v "$PWD:/src" -w /src gbos-kbuild \
  sh -c 'KDIR=/build/out KVER=6.18.21-gbos-whl LLVM=1 sh scripts/build-gbos.sh'
```

### Direct `make` (No Helper Script)
```sh
make -C drivers/aic8800 -j"$(nproc)" \
  KDIR=/path/to/gbos-kernel-build \
  KVER=6.18.21-gbos-whl
```

The outputs are:
- `drivers/aic8800/aic_load_fw/aic_load_fw.ko`
- `drivers/aic8800/aic8800_fdrv/aic8800_fdrv.ko`
- `drivers/aic8800/aic_zlp_quirk/aic_zlp_quirk.ko`

Drop them into `gbos/modules/lib/modules/<KVER>/kernel/drivers/...`, run `depmod -b <GBOS>/gbos/modules <KVER>`, and copy the firmware as shown above.

*(If you want to eliminate the need to flatten `fw/aic8800D80/*` into `gbos/firmware/` at compile time, you can patch `drivers/aic8800/aic_load_fw/aicbluetooth.c` line 322 so custom `aic_fw_path` also appends `/aic8800D80/`.)*

### Installing From Windows PowerShell (Prebuilt Release)
```powershell
.\scripts\install-gbos.ps1 -TargetDrive D:
```

### Can I Use This on Regular Linux (Not GoogleBook OS)?
Yep! The driver source in `drivers/` and `fw/` is just upstream `shenmintao/aic8800d80`, so it works on normal Linux distros too — check [`UPSTREAM_README.md`](UPSTREAM_README.md) for regular `make && sudo make install` / DKMS instructions. The `gbos/` folder and the prebuilt `6.18.21-gbos-whl` release binaries are the GoogleBook OS-specific parts.

---

## Troubleshooting

- **`modprobe` fails / `Exec format error` / `disagrees about version of symbol`:**  
  Your `gbOS86` kernel version doesn't match `6.18.21-gbos-whl`. Rebuild from source against your exact kernel build directory.
- **No `wlan0` after boot (`aic_load_firmware` can't open `.bin`):**  
  Double check that `fw_patch_table_8800d80_u02.bin` and `fmacfw_8800d80_u02.bin` exist **directly** inside `gbos/firmware/` (not only in `gbos/firmware/aic8800D80/`), and that `aic_userconfig_8800d80.txt` exists inside `gbos/firmware/aic8800D80/`.
- **Dongle stuck as `a69c:5721` (USB drive):**  
  Check `gbos/logs/boot-N/stage0-dmesg.txt` for `ejected AIC8800 mass-storage`. Make sure `gbos/aic_eject` exists and is executable.
- **Wi-Fi works, Bluetooth doesn't:**  
  Check `lsmod` in `hwdetect.txt` for `btusb` and `aic_zlp_quirk`, and verify `stage0-dmesg.txt` shows `aic_zlp_quirk: attached USB submit fallback for device 368b:8d81 interface 0`.
- **Using a different AIC8800 chip (e.g. `aic8800DC`, `aic8800D80X2`, `aic8800D80N`):**  
  The matching firmware folders are included in `fw/` and the release archive — flatten whichever subfolder your chip needs into `gbos/firmware/` if `aic_load_fw` asks for it directly.

---

## License

This project is licensed under the **GNU General Public License v2.0 (GPL-2.0)** — see [`LICENSE`](LICENSE).  
Anyone is free to **use, study, modify, redistribute, and fork** this repository as long as derivative works stay under GPL-2.0 (same license as the Linux kernel and upstream `shenmintao/aic8800d80`).

## Credits

- [`shenmintao/aic8800d80`](https://github.com/shenmintao/aic8800d80) — upstream Linux AIC8800/AIC8800D80 Wi-Fi & Bluetooth driver source (pinned at commit `43db8006cb9b5fcd2b3191ecb7e3ea5962d39aaa`)
- [`linuxkid473/gbos-x86`](https://github.com/linuxkid473/gbos-x86) — GoogleBook OS (`gbOS86`) for ordinary x86 laptops
- Tested and packaged by [ejhay26](https://github.com/ejhay26) on a Lenovo IdeaPad 300-14ISK (`80Q6`)
