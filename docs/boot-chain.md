# Boot chain + bring-up notes

Confirmed from the GPL U-Boot 2009.08 tree (`board/freescale/mx50_rdp/`,
`include/configs/mx50_rdp.h`, `common/cmd_bootm.c`).

## What the stock bootloader does (Mini, E5061X)

- env: `bootcmd = run bootcmd_mmc`;
  `bootcmd_mmc = run bootargs_base bootargs_mmc; load_ntxkernel; bootm`
  `bootargs_base = setenv bootargs ... console=ttymxc0,115200 rootwait rw no_console_suspend lpj=3997696`
- `load_ntxkernel` (ntx_comm.c ~L332): reads a 512-byte header at **sector 2048**, checks
  the Netronix magic (`gszNtxBinMagicA` at offset 512-16), takes the image size from
  `*(u32*)(magic+8)`, then `mmc read` of that many sectors to `CONFIG_LOADADDR`
  (0x70800000) (+6 sectors slack). Falls back to reading `DEFAULT_LOAD_KERNEL_SZ` = 8192
  sectors if there is no signature.
- `bootm` -> `do_bootm` calls `ntx_prebootm()` which appends `hwcfg_p= hwcfg_sz=
  wave form_p= waveform_sz= mem=` and `root=/dev/mmcblk0pN rootfstype=ext4` (from
  `bSysPartType` / `bRootFsType` in the HWCONFIG blob), then bootm's the loaded image.
- **`CONFIG_OF_LIBFDT` is not enabled** in this U-Boot config and `do_bootm` passes no fdt
  argument: -> **the DTB has to be appended to the kernel image** (uImage covering
  zImage+DTB, or a dtb at a known offset), unless U-Boot is replaced. So
  `deviceinfo_append_dtb="true"` is the right default for a stock-Bootloader port; the
  artifact written at sector 2048 is a **uImage** (mkimage header + kernel + dtb).
- Alternative path others took (Glo HD / Clara): build a modern u-boot-fslc
  (`akemnad/u-boot-fslc` branch `kobo-2020-10`) and put it on the card so the DTB can be
  a separate file on a FAT boot partition. Bigger step.

## What "the Touch PoC" is

`depau/9fed6a67c44109c3c3194864771ac663` gist (Oct 2025): "PoC device tree source for
Kobo Touch N905C for mainline Linux". Same SoC family as the Mini (i.MX507). It boots,
mounts a rootfs from either SD, has UART console, power key, LEDs, SD/WiFi SDIO, PMIC,
and a `neonode,zforce` touch node — but **no working touch or e-paper driver** (mainline
has none for that board), IRQs commented out because they were causing interrupt storms.
It is a *starting reference* for writing a DTS, not a usable port.

## Why UART (serial console)

- The Mini has no mainline display driver yet, so on a mainline kernel the screen is
  blank until you write one. UART is then the only way to see whether the kernel booted,
  panicked, or hung at the same place: the kernel's earlycon/`stdout-path = "serial1"`
  output, U-Boot prompt, a shell (`init=/bin/sh`).
- The wiki's Mainlining FAQ: "There's really no point doing display till you have uart or
  USB working."
- The UART is not exposed on a connector: it's internal test pads on the board (3.3 V TTL,
  115200 8N1; serial1 = ttymxc0 per U-Boot/DT). Requires a USB-TTL adapter and soldering
  or pogo pins. Serial is NOT needed for: stock firmware / KOReader, flashing a
  known-good SD image, or after a display driver works.
- Fallback without a cable: write dmesg to RAM and read it after reboot (wiki FAQ).
