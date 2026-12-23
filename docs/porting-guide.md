# postmarketOS porting guide — verified copy

Source: the postmarketOS wiki "Porting to a new device" tree (+ "Mainlining Guide",
"Mainlining", "Mainlining FAQ", "Deviceinfo Reference", "Using ebook reader hardware"),
read through the Nura mirror on 2026-12-23. The live
wiki (wiki.postmarketos.org) and gitlab.postmarketos.org serve an **Anubis anti-bot
challenge** to plain fetches; the mirror (`wiki.nura.eco`, `docs.nura.eco`) is readable.
Diffs vs. my first draft are at the bottom.

## 0. House rules & first checks

- read the Code of Conduct + **AI Policy** (bans patches made fully or partly with
  generative AI) before upstreaming anything.
- Ask in `#porting:postmarketos.org` (Matrix) / `#nura-porting` (OFTC) if stuck.
- Check the wiki **Devices** page: is the device already supported?
  **Result: `kobo-n705` / Kobo Mini is NOT in the device list (allpages → no page, search
  "kobo" returns 12 devices, none is the Mini).** The i.MX507 Kobo pages that exist are
  `kobo-aura` (N514) and `kobo-kraken` (Glo, N613): both `booting = no`, `packaged = no`,
  no kernel package. There is **no `i.MX507` SoC page** and no i.MX50 row in the
  Mainlining supported-SoCs table (only i.MX6 SLL / SoloLite). → this is greenfield.
- ≥ 10 GB free disk, run on Linux.

## 1. How pmbootstrap is installed

Linux only (not WSL). The wiki's install page (Pmbootstrap/Installation) uses the Nura
fork:

```sh
git clone https://gitlab.nura.eco/nura/pmbootstrap.git --depth 1
cd pmbootstrap
mkdir -p ~/.local/bin
ln -s "$PWD/pmbootstrap.py" ~/.local/bin/pmbootstrap
pmbootstrap --version
```

(Also: `uv tool install --python 3.11 git+https://gitlab.nura.eco/nura/pmbootstrap.git`,
`pip install .`, or a distro package — or upstream from gitlab.postmarketos.org.
Old notes used the upstream `gitlab.postmarketos.org/postmarketOS/pmbootstrap`.)

## 2. `pmbootstrap init` + generating the device package

```sh
pmbootstrap pull        # if already installed
pmbootstrap init
```

Answers:

- work path: default `~/.local/var/pmbootstrap` (~10 GB free)
- release channel: **edge** (new ports / downstream devices live here)
- vendor/codename: `kobo` / `n705` → "*You are about to do a new device port for
  'vendor-codename'*" → `y`
- **Kernel: mainline** (not downstream)
- **Device architecture: `armv7`** (32-bit ARM; `armhf` is ARMv6 only, `aarch64` 64-bit)
- Manufacturer `Kobo`, Name `Mini`, Year `2012`
- **Chassis: `tablet`** (enum: watch, desktop, embedded, container, convertible, handset,
  tablet, laptop, vm, server)
- *Does the device have an sdcard or other external storage medium?* → **`n`** (the Mini's
  only SD is internal; no user-accessible slot)
- *Which flash method does the device support?* → **`none`** (choices: fastboot, heimdall,
  mtkclient, rkdeveloptool, uuu, none). Mini has no USB flash tool — SD only.
- *Analyze a boot.img?* → skip (non-Android device).
- UI: `xfce4` per the wiki hint, but for an e-reader the wiki's e-reader page says UI is
  basically DIY (SXMO / AIR / matchbox); `none` is fine for bring-up.

pmbootstrap then generates, under
`~/.local/var/pmbootstrap/cache_git/pmaports/device/<category>/`:

- `device-kobo-n705/` — the device package (`deviceinfo`, `APKBUILD`, configs)
- `linux-kobo-n705/` — kernel package (for downstream). For **mainline** the wiki says
  devices usually share an SoC kernel package (`linux-postmarketos-...`); the i.MX6
  e-readers use **`linux-postmarketos-imx-ereader`** (category `testing`) as their shared
  package. i.MX50 is not covered by it yet, so a per-device kernel package under
  `device/testing/` is the fallback the guide describes.

Category: **new mainline ports go to `testing`**; downstream → `downstream`.
(`Mainlining#Supported SoCs` keeps a shared cargo table; add the SoC there when ready.)

Devices *with upstream DT + a mainline kernel used by postmarketOS*: the Kobo Clara HD,
Clara 2E, Libra H2O (all i.MX6 SLL) use `linux-postmarketos-imx-ereader`. Upstream DTSes
that exist (torvalds/linux master, `arch/arm/boot/dts/nxp/imx/` since the dts reorg):
`imx50-kobo-aura.dts`, `imx6sl-kobo-aura2.dts`, `imx6sll-kobo-clara2e-a/b-common.dtsi`,
`imx6sll-kobo-clarahd.dts`, `imx6sll-kobo-librah2o.dts`. **No `imx50-kobo-*.dts` for the
Mini yet.** The Aura DTS (N514, board E606F0B) is the closest i.MX50 sibling — mainline
booting, epd_pmic via `ti,tps65185`, `netronix,ntxec`, elan touch.

## 3. Device package (`device-kobo-n705`)

Files: `deviceinfo`, `APKBUILD` (depends on the kernel package), optional config files.
Edit `deviceinfo` as needed (deviceinfo reference: `docs.nura.eco/pmaports/main/.../
deviceinfo-reference.html`; machine-parsed, case-sensitive, most values lowercase):

```
deviceinfo_format_version="0"
deviceinfo_name="Kobo Mini"
deviceinfo_manufacturer="Kobo"
deviceinfo_codename="kobo-n705"
deviceinfo_year="2012"
deviceinfo_dtb="fsl/imx50-kobo-n705"        # path==name under /usr/share/dtb, no .dtb suffix
deviceinfo_append_dtb="false"               # default; true = dtb appended to kernel image
deviceinfo_arch="armv7"
deviceinfo_chassis="tablet"
deviceinfo_external_storage="false"         # obsolete per reference, still in examples
deviceinfo_flash_method="none"
deviceinfo_partition_type="msdos"           # default is now gpt; old U-Boot wants MBR
deviceinfo_drm="true"                       # only when the mainline kernel gives DRM.
                                            # e-reader mainline gives a DRM interface
                                            # (fbdev only on vendor kernels).
```

Notes from the device-package subpage (Porting_to_a_new_device/Device_package):

- **minimal initramfs** — if the boot partition is < ~16 MB or kernel flash says
  "image too large": `deviceinfo_create_initfs_extra="true"`
- **rootfs sector size** — if UFS uses 4K sectors: `deviceinfo_rootfs_image_sector_size="4096"`
- **flash offsets** — skipped on non-Android; `pmbootstrap bootimg_analyze path/to/boot.img`
  later (also `deviceinfo_kernel_cmdline*` were obsoleted by MR 7708 → `kernel-cmdline.d`)
- **DTB location** — with `deviceinfo_header_version` ≥ 2 fill `deviceinfo_dtb="samsung/exynos4412-i9300"`-style
- **MBR** — "non-Android devices: pmbootstrap uses GPT as default for SD card/disk installs.
  If your device doesn't support GPT (e.g. it uses an old U-Boot version), add
  `deviceinfo_partition_type="msdos"`." → apply to the Mini (U-Boot 2009.08)
- **DRM** — add `deviceinfo_drm="true"` if running a mainline kernel; Wayland UIs are
  hidden without it.

Then:

```sh
pmbootstrap checksum device-kobo-n705
pmbootstrap build device-kobo-n705
```

The e-reader wiki page (`Using_ebook_reader_hardware`) notes
- package **`postmarketos-base-eink`** collects e-reader config quirks
- avoid cursor blink (`/sys/class/graphics/fbcon/cursor_blink`), animations, and auto
  frontlight
- SXMO is the recommended session (sets `SXMO_MONITOR`, `SXMO_TOUCHSCREEN_ID`,
  `SXMO_SWAY_SCALE`, Xft.dpi ~300–350, `xrandr -o left`); AIR (AwesomeWM) is another
  option; `swaymsg output Unknown-1 transform 270` rotates under sway
- readers: KOReader (not packaged), Quill/Inkbox (not packaged), Foliate (packaged,
  renders nothing), Plato (WIP aport)
- DRM/framebuffer drivers **do not support rotation**, so most e-reader software is forced
  into landscape; with vendor kernel only `/dev/fb0` exists and userspace must call
  vendor ioctls for refreshes; with mainline a DRM interface appears and the text console
  works out of the box, but **waveform must be available before the module probes**

## 4. Kernel package

Two subpages:

- `Porting_to_a_new_device/Kernel_package/Downstream` — vendor source (search GitHub for
  `android_kernel_<vendor>_<codename>` etc.), `cp /proc/config.gz` from the device, fill
  the APKBUILD, `pmbootstrap checksum linux-<vendor>-<codename>`, `pmbootstrap build ...`,
  `pmbootstrap kconfig check`, `pmbootstrap kconfig edit`. (Not our route.)
- `Draft:Porting_to_a_new_device/Kernel_package/Mainline` (WIP):
  1. check SoC support — not listed → look for the SoC codename under
     `arch/arm/boot/dts/` in torvalds/linux; a sibling DTS is a positive indicator
  2. find the shared kernel package `linux-postmarketos-<socvendor>-<codename>`
     (check the SoC wiki page; pmaports `device/community/` or `device/main/`)
  3. get the kernel source: community fork from the "community page" link on the SoC
     page, or `linux-stable`/`linux-edge` straight from kernel.org
  4. copy the shared package to `device/testing/linux-kobo-n705`, change `pkgname`/
     `pkgdesc`, keep `source=`
  5. **add the Device Tree**: search `arch/arm/boot/dts/` for the codename; if missing you
     write one; make sure the DTS is compiled (most mainline kernels compile all DTSes in
     the dir); install the `.dtb`/`dtb.img` to the boot partition (see existing device
     packages)
  6. `pmbootstrap checksum` / `pmbootstrap build linux-kobo-n705`

`Mainlining_Guide` additionally covers:
- **serial cable strongly recommended** ("There's really no point doing display till you
  have uart or USB working" — FAQ). `dmesg` to RAM also possible.
- kernel packaging with multi-device: **DTB is no longer appended to the kernel image**;
  all dtbs go to `/usr/share/dtb`, `postmarketos-mkinitfs` appends the right one.
- DTS: start from an existing working file in the kernel tree (e.g. i.MX6 e-reader DTBs).
- `envkernel.sh` for fast out-of-tree kernel builds inside a pmbootstrap chroot.
- upstream via `b4` (not the priority yet; note the AI policy).

## 5. Image generation + flashing

Per `Porting_to_a_new_device/Generating_image_and_flashing`:

- `pmbootstrap install` — builds a chroot of the full install, asks for passwords,
  generates the image; "for SD card installations -- flashes the generated image to the
  specified SD card"
- SD/USB install: `pmbootstrap install --disk=/dev/mmcblk...` (device path **without**
  partition number; this overwrites everything — the guide warns to double-check and back
  up)
- flashing: with `deviceinfo_flash_method="none"` there is nothing for `pmbootstrap
  flasher` to do; use `pmbootstrap export` → `/tmp/postmarketOS-export/` (symlinks) with
  `boot.img`, `uImage`, `vmlinuz`, `<vendor>-<codename>.img` and flash with your own method
- `pmbootstrap flasher flash_rootfs` / `flash_kernel` only for devices with a flash method

### Kobo-specific install notes (wiki: Kobo Clara HD page)

- **Original SD card (or a dd copy) is recommended**: the unpartitioned space at the start
  of the card holds the **E-ink waveform**, copied on boot to
  `/lib/firmware/imx/epdc/epdc.fw`. It is device-specific.
- replace internal µSD: pull card, `dd if=/dev/sdX of=clara-backup.img`, clone onto a
  bigger card, then `pmbootstrap install --sdcard`
- e-reader cloning on the Mini (per our U-Boot notes): waveform is at SD **sector 14336**,
  hwcfg at 1024, kernel at 2048 — a clone keeps all of it.

## 6. After flashing: first boot / wiki / upstream

- wiki page name format: `Kobo Mini (kobo-n705)` (cf. `Kobo Clara HD (kobo-clara)`,
  `Kobo Libra H2O (kobo-librah2o)`)
- submit device + kernel package to pmaports (`testing` for mainline, `downstream` for
  vendor)
- device page infobox fields as seen on existing Kobo pages: chipset, CPU, GPU (`PXP + EPDC`),
  display, storage, memory, architecture, status_* (usbnet, flanking, touch, screen, wifi,
  ..), `booting`, `packaged`, `kernelpackage = {{Kernel package|postmarketos-imx-ereader|testing}}`

## Diffs vs. my first (reconstructed) draft

- pmbootstrap install: **Nura fork at `gitlab.nura.eco/nura/pmbootstrap.git`** (plus uv/pip
  variants) — draft only had the upstream URL.
- init prompts: **architecture `armv7`** is an explicit prompt; **chassis is an enum and
  `tablet` fits** (draft had it, not flagged as enum); flash method for this device =
  **`none`** prompt exists.
- Category: mainline → **`testing`**, downstream → `downstream` (draft said testing only
  for mainline; confirm).
- Kernel package: the realistic shared candidate is **`linux-postmarketos-imx-ereader`**
  (i.MX6 e-readers, category `testing`) — not mentioned in draft.
- `deviceinfo`: `deviceinfo_partition_type="msdos"` default **gpt** and msdos note is on
  the Device package subpage (matches draft); `deviceinfo_drm="true"` needed for DRM UIs;
  DRM is now mentioned; `deviceinfo_append_dtb` default `false` (DTB goes to `/usr/share/dtb`
  on multi-device kernels — the old "append to zImage" assumption is wrong for mainline);
  `deviceinfo_external_storage` is marked obsolete in the reference.
- `Mainlining_Guide` says a **serial cable is strongly recommended**; DTBs are not
  appended to the kernel image for multi-device kernels.
- Flashing: `pmbootstrap export` → `/tmp/postmarketOS-export/{boot.img,uImage,vmlinuz,<codename>.img}`;
  `--disk=`/`--sdcard` install for SD-only devices; the Kobo Clara page's
  waveform-on-SD-install is directly relevant to the Mini.
- `Using ebook reader hardware` page exists and is relevant (postmarketos-base-eink,
  SXMO/AIR, no rotation in DRM/fb, KOReader/Quill not packaged).
