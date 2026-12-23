# Kobo Mini (N705) hardware notes

Derived from the official GPL kernel (`kobolabs/Kobo-Reader/hw/imx507/linux-2.6.35.3.tar.bz2`)
and U-Boot (`hw/imx507/u-boot-2009.08.tar.gz`).

## Board identification

- PCB id 27 = **E50612** (`mx50_ntx_io.c: check_hardware_name()`), mapped to internal id 9.
  `mx50_rdp.c` has `if (9 == check_hardware_name())` everywhere for E5061X.
- `case 9:` = no keypad (`NoKey_keymapping`), i2c0 = E60612 board info (shared table).
- Storage (`mx50_rdp.c` ~L2602): for 9 -> `mxcsdhc3 = mmc1_data` (**internal µSD**, SD3),
  `mxcsdhc2 = mmc_wifi_data` (SDIO wifi, SD2), SD1 no card (no card detect, `sdhc_get_card_det_status`).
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
  hsync 8, vsync 2, margins 4/98/4/9 — `mx50_rdp.c` L1256, timing entry at L1329
  (vscan_holdoff 4, sdoed_width 10, sdoed_delay 20, sdoez_width 10, sdoez_delay 20,
  gdclk_hp_offs 420, gdsp_offs 20, gdoe_offs 0, gdclk_offs 11, num_ce 3).
- The active `panel_modes[]` table depends on `EPD_TIMING_TW20110817` (defined at L79), so the
  ED050 timing lives in the `#elif defined(EPD_TIMING_TW20110815)` branch; check which
  `panel_modes` the shipped kernel actually built with (uImage in tree, r6495).
- Waveform selection (`mxc_epdc_fb.c` ~L3857): read byte `*(wv+0x0d)` = FPL platform.
  0x03/0x04 = V110/V110A -> `epdc_mode[1]`. V220 (0x06) + bPCB 27 -> `epdc_mode[4]`
  comment says "v220 parameters for E50612".
- Waveform is loaded by U-Boot from SD sector 14336 and passed in RAM
  (`FW_IN_RAM` hack: `gpbWF_vaddr`, `gdwWF_size`, cmdline `waveform_p=`/`waveform_sz=`).
- Mainline side: i.MX50 has a mainline EPDC driver (`drivers/video/fbdev/mxsfb` is not it;
  look at `drivers/video/fbdev/`/`drivers/gpu/drm/` for the mx3fb/EPDC lineage and the
  Kindle 4 EPDC patches as the closest reference). No mainline Kobo panel driver exists.
- Framebuffer writes from userspace: FBInk (`NiLuJe/FBInk`) shows the hardware path works;
  it exploits `/dev/fb0` + `mxcfb` EPDC ioctls.

## Touch

- `drivers/input/touchscreen/zforce_i2c.c` (CONFIG_TOUCHSCREEN_ZFORCE=y).
- `bTouchType == 4` = IR touch (`mx50_ntx_io.c` L1779). Mini uses the same class as Touch.
- Mainline: `neonode,zforce` on I2C is bound in the depau Touch N905C PoC DT; needs DT
  (i2c address 0x50, IRQ GPIO, reset GPIO) — pins from `mx50_ntx_io.c` L1779 / L1786.

## U-Boot (2009.08)

- `board/freescale/mx50_rdp/ntx_comm.c` defines the SD layout:
  SN=1, HWCFG=1024, KERNEL=2048, INITRD=12288, INITRD2=8192, WAVEFORM=14336, LOGO=18432.
- `load_ntxbins` loads hwcfg/logo/waveform, appends `hwcfg_p= hwcfg_sz= waveform_p=
  waveform_sz= mem= lpj=` to bootargs.
- `get_PCBA_id`, `mf_sd_wp`, `mf_adc`, `get_up_ver` commands exist.
- On E50612 / `bCustomer==9` the U-Boot LED colours: ISD=R0G0B1 etc. (debug aid).
- Stock uImage built from this tree: `arch/arm/boot/uImage` (r6495, 2013-04, load 0x70008000).

## Mainline port checklist

- [ ] `imx50-kobo-n705.dts` (adapt `depau` Touch N905C PoC: board ID 27, E5061X SD order,
      EPDC node + `ed050xxx` panel mode, zForce i2c, PMIC mc13892, UART console, key-power)
- [ ] mainline EPDC/panel support: DT binding + carry the Freescale driver forward or
      write a `mx3fb`-style `mxsfb`? -> use the Kindle 4 EPDC mainline patches as template
- [ ] waveform: keep using the SD blob via `waveform_p=`/`waveform_sz=` (U-Boot already passes
      it); do NOT ship proprietary waveform in the kernel
- [ ] touch: bind `neonode,zforce` from DT, IRQ + reset GPIOs, multitouch
- [ ] WiFi: SDIO (CyberTan/BCM43362? check `mx50_works/` board files) — later
- [ ] pmaports: `device-kobo-n705` + `linux-kobo-n705`
