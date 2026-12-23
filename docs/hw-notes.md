# Kobo Mini (N705) hardware notes

Derived from the official GPL kernel (`kobolabs/Kobo-Reader/hw/imx507/linux-2.6.35.3.tar.bz2`)
and U-Boot (`hw/imx507/u-boot-2009.08.tar.gz`), and cross-checked 2026-12-23 against the
postmarketOS wiki (Nura mirror) and the upstream kernel tree (torvalds/linux master).

## Board identification (verified in the GPL tree)

- PCB id **27 = E50612** (`mx50_ntx_io.c: check_hardware_name()` -> pcb_id 9).
  `mx50_rdp.c` has `if (9 == check_hardware_name())` branches for the E5061X board.
- `case 9:` in `mx50_rdp.c` (L2580): no keypad -> `keypad_plat_data.matrix = NoKey_keymapping`,
  i2c0 = `mxc_i2c0_E60612_board_info` (shared table).
- Storage (`mx50_rdp.c` ~L2602): for 9 -> `mxcsdhc3 = mmc1_data` (**internal µSD**, SD3),
  `mxcsdhc2 = mmc_wifi_data` (SDIO wifi, SD2); SD1 has no card
  (`sdhc_get_card_det_status` returns 1 for devid 0, i.e. no external SD).
  IOMUX: SD3 enabled, SD2/SD1 disabled for E50612 (L2267-2273).
- HW config blob comes from U-Boot: magic `"HW CONFIG "`, `v1.0`, struct `NTX_HWCONFIG`
  (`ntx_hwconfig.h`); kernel gets `hwcfg_p=` / `hwcfg_sz=` in bootargs and ioremaps it
  (`_parse_cmdline`, `hwcfg_p_setup`). Fields of interest: `bPCB`, `bTouchType`,
  `bDisplayResolution`, `bFrontLight`, `bCPUFreq`.
- Pin macros in `mx50_rdp.c` L88-L120: EPDC D0-D7 = GPIO3_0..7, GDCLK/GDSP/GDOE/GDRL =
  GPIO3_16..19, SDCLK 3_20, SDOE 3_23, SDLE 3_24, SDSHR 3_26, BDR0/1 = GPIO4_23/24,
  SDCE0..2 = GPIO4_25..27, EPDC_VCOM = GPIO4_21, EPDC_PWRSTAT = GPIO3_28,
  PMIC_WAKE = GPIO6_16, PMIC_INT = GPIO6_17, ELCDIF_PWR_ON = GPIO2_21.

## Display (EPDC)

- Driver: `drivers/video/mxc/mxc_epdc_fb.c` (mxc_epdc_fb, Freescale i.MX50 EPDC fb).
- Mini panel: `ed050xxx_mode`, name `"ED050XXXX"`, 800x600, refresh 85, pixclock 26666667,
  hsync 8, vsync 2, margins 4/98/4/9 — `mx50_rdp.c` L1256; timing entry at L1329
  (vscan_holdoff 4, sdoed_width 10, sdoed_delay 20, sdoez_width 10, sdoez_delay 20,
  gdclk_hp_offs 420, gdsp_offs 20, gdoe_offs 0, gdclk_offs 11, num_ce 3).
  **Open point:** that table is inside the `#elif defined(EPD_TIMING_TW20110815)` branch
  while `EPD_TIMING_TW20110817` is defined at L79 — check which `panel_modes[]` the
  shipped kernel (uImage in tree, r6495) actually built with.
- Waveform selection (`mxc_epdc_fb.c` ~L3857): read byte `*(wv+0x0d)` = FPL platform.
  0x03/0x04 = V110/V110A -> `epdc_mode[1]`. V220 (0x06) + bPCB 27 -> `epdc_mode[4]`,
  comment says "v220 parameters for E50612".
- Waveform is loaded by U-Boot from SD sector 14336 and passed in RAM (`FW_IN_RAM` hack:
  `gpbWF_vaddr`, `gdwWF_size`, cmdline `waveform_p=` / `waveform_sz=`).
- Framebuffer writes from userspace: FBInk (`NiLuJe/FBInk`) shows the hardware path
  works; it uses `/dev/fb0` + `mxcfb` EPDC ioctls.

## Touch

- `drivers/input/touchscreen/zforce_i2c.c` (CONFIG_TOUCHSCREEN_ZFORCE=y).
- `bTouchType == 4` = IR touch (`mx50_ntx_io.c` L1779); IR touch interrupt at L1779/1786.
- Mainline: `neonode,zforce` on I2C (the depau Touch N905C PoC DT binds it at 0x50, IRQ
  GPIO5_15, reset GPIO5_26 — Touch values, verify for the Mini).

## U-Boot (2009.08)

- `board/freescale/mx50_rdp/ntx_comm.c` defines the SD layout:
  SN=1, HWCFG=1024, KERNEL=2048, INITRD=12288, INITRD2=8192, WAVEFORM=14336, LOGO=18432.
- `load_ntxbins` loads hwcfg/logo/waveform, appends `hwcfg_p= hwcfg_sz= waveform_p=
  waveform_sz= mem= lpj=` to bootargs.
- `get_PCBA_id`, `mf_sd_wp`, `mf_adc`, `get_up_ver` commands exist.
- Stock uImage built from this tree: `arch/arm/boot/uImage` (r6495, 2013-04, load 0x70008000).

## Cross-check against postmarketOS / upstream (2026-12-23)

- **No `kobo-n705` device page, no i.MX507 SoC page, no i.MX50 row in the Mainlining
  supported-SoCs table.** Only i.MX6 SLL / i.MX6 SoloLite listed (Y for CPU/UART/storage/
  USB/display/pinctrl/i2c/spi/audio/thermal/suspend).
- Existing i.MX507 Kobo pages: **`kobo-aura` N514** (`booting = no`, `packaged = no`,
  "Kernel is 2.6, will require patching", notes: "reports that this device boots mainline;
  missing on top of mainline for Clara HD: support for EPDC versions < 20, display
  definition (PMIC for the display is there)"; upstream DTS
  `arch/arm/boot/dts/nxp/imx/imx50-kobo-aura.dts`) and **`kobo-kraken` Glo N613**
  (`i.MX507`, `booting = no`, `packaged = no`, 256 MB).
- Upstream DTSes in torvalds/linux master under `arch/arm/boot/dts/nxp/imx/`:
  `imx50-kobo-aura.dts`, `imx6sl-kobo-aura2.dts`, `imx6sll-kobo-clara2e-{a,b}.dts` +
  `-common.dtsi`, `imx6sll-kobo-clarahd.dts`, `imx6sll-kobo-librah2o.dts`.
  No `imx50-kobo-n705.dts` (or any i.MX50 Mini DTS) yet. The Aura DT confirms i.MX50
  mainline boots with `stdout-path = "serial1:115200n8"`, memory@70000000 256 MB (the
  Mini has 128 MB -> `reg = <0x70000000 0x8000000>`), `ti,tps65185` EPD PMIC and
  `netronix,ntxec`.
- i.MX6 SLL Kobo devices (Clara HD, Clara 2E, Libra H2O) use shared kernel package
  **`linux-postmarketos-imx-ereader`** (category `testing`), with `postmarketos-base-eink`.
  Their mainline EPD works via a DRM interface; waveform must be present before the module
  probes; DRM/fb drivers have **no rotation** support.
- The depau Touch N905C PoC DT (Oct 2025) is the only i.MX507 device-tree effort besides
  the Aura; it boots, mounts rootfs from SD, but has no e-paper/touch drivers and IRQs
  commented out.

## Mainline port checklist

- [ ] `imx50-kobo-n705.dts` — start from `imx50-kobo-aura.dts` (closest i.MX50 sibling)
      + the depau Touch PoC; board ID 27 / E5061X SD order, 128 MB memory, `ed050xxx`
      800x600 panel, zForce i2c, mc13892 PMIC, serial1 console, key-power, LED
- [ ] EPDC/panel support: mainline i.MX50 EPDC + panel description + waveform; check
      whether `linux-postmarketos-imx-ereader` already carries the needed EPDC patches
      (e-reader mainline DRM) or whether i.MX50 needs EPDC < 20 handling
- [ ] waveform: keep using the SD blob via `waveform_p=` / `waveform_sz=` (U-Boot already
      passes it) and/or copy to `/lib/firmware/imx/epdc/epdc.fw`; do NOT ship proprietary
      waveform in the kernel
- [ ] touch: bind `neonode,zforce` from DT, IRQ + reset GPIOs, multitouch
- [ ] WiFi: SDIO chip — identify from `mx50_rdp.c` (`mmc_wifi_data`) — later
- [ ] pmaports: `device-kobo-n705` + kernel package; deviceinfo `partition_type=msdos`,
      `flash_method=none`
- [ ] serial console pads on the planar (UART1/serial1 115200 8N1 per Aura DT) — for
      bring-up; "no point doing display till you have uart or USB working" (wiki)
