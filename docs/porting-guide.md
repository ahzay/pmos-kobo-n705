# postmarketOS porting guide (saved copy)

Notes from the postmarketOS wiki "Porting to a new device" and "Mainlining Guide",
captured 2026-12-23 (the wiki serves an anti-bot challenge to plain fetches; these are
reconstructed from wiki search excerpts and the Nura mirror).

## 1. Set up pmbootstrap

```sh
git clone https://gitlab.postmarketos.org/postmarketOS/pmbootstrap.git
cd pmbootstrap
alias pmbootstrap=$PWD/pmbootstrap.py
pmbootstrap init
```

- Use the `edge` branch for `downstream` devices.
- At the vendor/codename prompt, `kobo/n705` does not exist yet -> answer y to create a new port.
- Kernel choice: **mainline** (this port).
- Metadata prompts: manufacturer (Kobo), name (Mini), year (2012), chassis (tablet), SD card? n
  (the Mini's only SD is internal; it has no user-accessible slot).

## 2. What packages a port needs

Located in pmaports under `device/{category}/` and `device/{category}/linux-*`:

- `device-kobo-n705/`
  - `deviceinfo` — metadata + flashing/partition options
  - `APKBUILD` — depends on the kernel package
- `linux-kobo-n705/` (or a shared SoC kernel package; i.MX50 has no shared one, so per-device)
  - `APKBUILD` — kernel source, patches, config
  - `config-kobo-n705.armv7` — defconfig

For downstream kernels the package is `linux-kobo-n705`; for mainline use
`linux-postmarketos-<vendor><soc>` style naming if a shared package exists, otherwise a
dedicated package.

## 3. Deviceinfo essentials (from the deviceinfo reference)

```
deviceinfo_format_version="0"
deviceinfo_name="Kobo Mini"
deviceinfo_codename="kobo-n705"
deviceinfo_year="2012"
deviceinfo_dtb="fsl/imx50-kobo-n705"        # mainline DT
deviceinfo_arch="armv7"
deviceinfo_flash_offset_kernel="..."        # from bootimg_analyze
deviceinfo_flash_offset_ramdisk="..."
deviceinfo_flash_offset_second="..."
deviceinfo_flash_offset_tags="..."
deviceinfo_flash_pagesize="2048"
deviceinfo_generate_bootimg="true"
```

- U-Boot on this device is legacy 2009.08; GPT may not be supported by its boot script ->
  use `deviceinfo_partition_type="msdos"` unless the bootloader is replaced.
- MBR/partition layout is done by pmbootstrap; for an SD-boot device the boot partition is
  what stock U-Boot loads from (see the SD layout section below).
- `deviceinfo_external_storage="false"` (internal card only).
- `deviceinfo_append_dtb="true"` only if the bootloader can't pass a separate DT; the N705
  PoC DT is a .dts compiled to a DT image.

## 4. Kernel package

1. `pmbootstrap aportgen linux-postmarketos-...` (or hand-write) — source = mainline tarball.
2. Apply patches: DT (`imx50-kobo-n705.dts`), any driver patches (see the port's driver notes).
3. `pmbootstrap checksum linux-kobo-n705`
4. `pmbootstrap kconfig check linux-kobo-n705` — fix warnings with `pmbootstrap kconfig edit`
5. `pmbootstrap build linux-kobo-n705`

## 5. Install / test

- `pmbootstrap install` produces a rootfs image + boot image.
- Mini has no fastboot/heimdall; the only flash path is the **internal microSD**.
  Write the image with `dd` (pmbootstrap's `--sdcard`/install-to-SD flow writes a raw image;
  for this device the whole image goes on the internal card).
- Keep a dump of the original card (`dd if=/dev/sdX of=n705-stock.img`) before flashing.

## 6. Flashing: internal microSD layout

Stock U-Boot 2009.08 loads from the internal card by sector number (from
`u-boot-2009.08/board/freescale/mx50_rdp/ntx_comm.c`):

| Sector | Content |
|---|---|
| 1 | serial number |
| 1024 | HW CONFIG blob (`hwcfg`) |
| 2048 | kernel (`uImage`) |
| 8192 / 12288 | initrd (recovery / normal) |
| 14336 | waveform |
| 18432 | logo |

U-Boot appends `hwcfg_p=`, `hwcfg_sz=`, `waveform_p=`, `waveform_sz=`, `mem=` to the kernel
cmdline after copying those blobs into the top of RAM.

## 7. Wiki page + upstream

- Create a device wiki page (format: `Kobo_Mini_(kobo-n705)`).
- Submit device + kernel packages as a pmaports MR.

## References

- Porting to a new device: https://wiki.postmarketos.org/wiki/Porting_to_a_new_device
- Mainlining guide: https://wiki.postmarketos.org/wiki/Mainlining_Guide
- Deviceinfo reference: https://wiki.postmarketos.org/wiki/Deviceinfo_reference
- Device categorization: https://wiki.postmarketos.org/wiki/Device_categorization
