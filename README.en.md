# Huananzhi H76MD422 (B760M-D4 V2.0) — BIOS microcode 0x133 update kit

Replaces the CPU microcode that this board actually loads (0x104) with **0x133**, plus a ready-to-use UEFI flashing stick and a rollback image.

> Board: Huananzhi B760M-D4 V2.0 (firmware code H76MD422), built on the vendor release dated 2025-09-18 ("更新 12F / PCIE 4.0").
> Tested on: i5-14600KF + B760M-D4 + 2×16GB DDR4, flashed and booted successfully.
>
> Sister repo: microcode **0x137** (latest, requires relocating the microcode block, **not hardware-verified**) → <https://github.com/Koicik/H76MD422-BIOS-137>

## Why this exists

The vendor image is labelled "更新 12F" but the CPU keeps running **0x104**. There are two microcode FFS files in the image:

| FFS file | Offset | CPUID 06-B7-01 version |
| --- | --- | --- |
| `17088572-377F-44EF-8F4E-B09FFF46A070` | 0x8303E8 | 0x104 |
| `8C9D155D-741B-4602-8EE1-E8086457EE5F` | 0xA1A718 | 0x12F |

All 10 microcode entries in the FIT table (at 0xA1A580) point at the **first** file, so the 0x12F copy is never referenced and never loaded.

Version lineage for CPUID 0xB0671 (from Intel's `Intel-Linux-Processor-Microcode-Data-Files`):

| Version | Date | Size |
| --- | --- | --- |
| 0x104 | 2022-04-19 | 197,632 B |
| 0x12F | 2025-03-17 | 219,136 B |
| 0x133 | 2025-10-08 | 219,136 B |
| 0x137 | 2026-02-18 | 246,784 B |

This repo ships **0x133** because the slot at 0xB33B30 is exactly 219,136 bytes and 0x133 is the same length — a true in-place swap, not a single byte in the image shifts. 0x137 is 246,784 bytes, i.e. 27,648 bytes too large; the biggest contiguous free area in the image is only 224,424 bytes (0xC09340–0xC3FFE8), so it does not fit. Pushing it would require relocating modules, where a mistake means no boot. That's why 0x137 lives in a separate repo.

Only 217,739 bytes change in total (the microcode block + FIT entry 7 address/checksum). FV header, block map, FFS file table, descriptor, ME region and everything after 0xC80000 are byte-identical to the vendor image. Details: [docs/tech-details.md](docs/tech-details.md).

## Contents

```
flash-kit/                     ← copy the CONTENTS to the root of a FAT32 USB stick
  startup.nsh                  menu only; runs nothing by itself
  1.nsh      → flash 0x133
  2.nsh      → restore the pre-mod image
  EFI/
    Fpt.efi                    Intel Flash Programming Tool
    fparts.txt
    H76MD422_133_bios.bin      12,648,448 B  BIOS region (this is the one you flash)
    H76MD422_133_full.bin      16,777,216 B  full image (fallback only)
    ROLLBACK_bios.bin          12,648,448 B  pre-mod BIOS region
    BOOT/bootx64.efi, bootia32.efi
```

**Do not mix these up.** `FPT -bios -f` requires the file size to equal the region size, so only the 12,648,448 B `_bios.bin` works. Feeding the 16 MB full image to `-bios -f` is rejected with `file size does not match region size`; use plain `FPT -f` instead.

Region layout, read from FLREG1 in the Flash Descriptor — note the BIOS region starts at **0x3F0000**, not 0x800000:

| Region | Range | Size |
| --- | --- | --- |
| Descriptor | 0x000000–0x000FFF | 4 KB |
| ME | 0x001000–0x3DAFFF | ~3.8 MB |
| BIOS | 0x3F0000–0xFFFFFF | 12,648,448 B |

## Flashing

1. **Disable Secure Boot first.** The bundled EFI binaries are unsigned (PE certificate table length = 0) and will be refused otherwise; this board has no built-in EFI Shell to fall back to. Re-enable afterwards.
2. Copy the contents of `flash-kit/` to the root of a **FAT32** USB stick, boot it in UEFI mode.
3. The menu runs **nothing automatically** — type `1.nsh` (flash) or `2.nsh` (restore) and press Enter. The shell does not append `.nsh` for you.
4. Each script does four steps: back up the current region → write → read back → write a result file and reboot after 5 s (or stop on failure). Success looks like `FPT Operation Passed`; backup and read-back should both be 12,648,448 bytes.
5. **Power-cycle**, then fix three settings in BIOS — see below.

## After flashing: settings are reset

`FPT -bios` writes the whole region, and the very first byte of the BIOS region (0x3F0000) is the NVRAM variable store, so every setting returns to the image's factory default:

| Item | Set to | If you forget |
| --- | --- | --- |
| Microcode switch (the one showing 104) | **Disabled** | Hangs at POST, cannot enter BIOS at all |
| VMD | **Enabled** | Blue screen 0x7B, boot drive not found |
| Secure Boot | as needed | — |
| Boot order | as needed | — |

## Verify

```
reg query "HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0" /v "Update Revision"
```

Expect `33 01 00 00` (0x133). Stock is `04 01 00 00`.

## Rollback

- Insert the same stick, boot, type `2.nsh` → writes `ROLLBACK_bios.bin` back.
- Or in the shell: `FPT -bios -f bios_backup.bin` (the backup made in step 4.1).
- If you can no longer reach the shell: slice the vendor `H76MD422.bin` from 0x3F0000, length 0xC10000, and flash it with `-bios -f`.

After a rollback, set the microcode switch back to **Enabled**.

## Checksums

| File | Size (B) | SHA256 |
| --- | --- | --- |
| `H76MD422_133_bios.bin` | 12,648,448 | `E8D23F63CA0B2ABE3CC09996115419B30A12DB503AB374C978498B0A0E025504` |
| `H76MD422_133_full.bin` | 16,777,216 | `ABEB828A71CF992D2E1D78D9A81515EEECFD7C4846714977ED90D5767A25159B` |
| `ROLLBACK_bios.bin` | 12,648,448 | `C11B5AD1A8693CEFBFFA42B9D11C5B1DAC4B91879007724A53D2388FA4DE9401` |
| `Fpt.efi` | 1,906,144 | `A31FADFD71EFD69F9220E12DD5D31C6A7606BC4B14EC57E87F4A7CC85D7D9297` |

MD5 for cross-checking against forum posts: `H76MD422_133_bios.bin` = `c419fb2c4c4c4b0a247398108263ce01`, `H76MD422_133_full.bin` = `8e920aa7cc010a56fcce8fa9cc122b95`.

## Cost and risk

- 0x12F and later include Intel's UVP/CEP enforcement. **If you stayed on 0x104 specifically to keep undervolting, do not flash this.** Undervolting after the update requires disabling `UnderVolt Protection` and `IA CEP`, and lowering `IA AC Loadline`.
- Losing power mid-flash means a brick. Keep the machine on a stable mains supply.
- Microcode loading only; Secure Boot and the ME region are untouched.
- 0x137 is not included here (does not fit), and the 0x12F variant is not included.

## Disclaimer

These images are derived from Huananzhi's official BIOS. All rights remain with the vendor. They are distributed only for owners of this exact board, for their own repair/upgrade work. Flashing a BIOS is high-risk — **at your own risk**. If the vendor objects, open an issue and it will be taken down.
