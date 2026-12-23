# pmos-kobo-n705 checklist

Status: **[x] done  [~] in progress  [ ] todo  [?] open question**
Commands assume repo root; `./pmb.sh` = pmbootstrap with `--config .tools/pmbootstrap.cfg --work .work`.

---

- [x] **0. Device identification (done)**
  - [x] Kobo Mini N705, PCB E50612 (`bPCB 27` -> `iHWID 9`), i.MX507, 800x600 ED050 EPDC, zForce IR touch, 128 MB, internal µSD only
  - [x] pin/board data from GPL kernel (`mx50_rdp.c`, `mx50_ntx_io.c`), HWCONFIG sector decoded, boot chain mapped (uImage @2048, waveform @14336, hwcfg @1024, no OF_LIBFDT)
  - [x] not already in pmOS (no kobo-n705 page, no i.MX50 SoC page)
  - [x] card backup dropped (card flaky); public `images/kobosdimg.img` obtained + verified (same hwcfg values, identical uImage, waveform FPL 0x06)

- [x] **1. Tooling**
  - [x] clone pmbootstrap (Nura fork) to `.tools/pmbootstrap`, pmaports `main` to `.work/pmaports`, `pmb.sh` wrapper, `./pmb.sh status` OK
  - [ ] `./pmb.sh -y init` -> edge, **kobo / n705**, kernel **mainline**, arch **armv7**, manufacturer Kobo, name Mini, year 2012, chassis **tablet**, ext SD **n**, flash method **none**, UI `none` (e-ink: no DE for bring-up)
    - when prompted "You are about to do a new device port for 'kobo-n705'. Continue?" -> **y**
    - result: `device/testing/device-kobo-n705/` and `linux-kobo-n705/` in `.work/pmaports/device/testing/` (or the generated dir shown in the log)
  - [ ] `./pmb.sh config device` shows `kobo-n705`; `./pmb.sh status` shows device + channel

- [ ] **2. Device tree `imx50-kobo-n705.dts`** (do this BEFORE init if you want; independent of pmbootstrap)
  - [ ] fetch the kernel tree to edit in: `curl -L https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-7.1.tar.xz | tar xJ` (or the akemnade `linux` commit from `linux-postmarketos-imx-ereader`: `_commit=8c68d420...` tarball) — put it in `.work/src/` (gitignored) for `make`
  - [ ] copy `arch/arm/boot/dts/nxp/imx/imx50-kobo-aura.dts` -> `imx50-kobo-n705.dts`, reuse `imx50.dtsi`
  - [ ] header: `model = "Kobo Mini (N705)"; compatible = "kobo,n705", "fsl,imx50";`
  - [ ] memory: `reg = <0x70000000 0x8000000>` (128 MB; Aura has 256 MB)
  - [ ] chosen: keep `stdout-path = "serial1:115200n8"` (U-Boot uses `ttymxc0`)
  - [ ] keys: `key-power` on **GPIO4_10** (`MX50_PAD_CSPI_MISO__GPIO4_10`, 0x0). Mini has **no hall, no frontlight** -> drop `event-hallsensor` / `event-frontlight` from Aura. Mini keypad is `NoKey` (bKeyPad 12) -> no kpp node
  - [ ] LED: keep Aura's `led-on` (`GPIO6_24` `MX50_PAD_PWM1__GPIO6_24`) if the Mini LED is on the same pin — **verify against `mx50_rdp.c` LED helpers / the schematic** (open)
  - [ ] EPD power: **Mini uses the mc13892 PMIC rails, not a TPS65185** (Aura's `pmic@68 ti,tps65185` is Aura-specific). Pins from `mx50_rdp.c`: `EPDC_VCOM = GPIO4_21`, `EPDC_PWRSTAT = GPIO3_28`, `EPDC_PMIC_WAKE = GPIO6_16`, `EPDC_PMIC_INT = GPIO6_17`. -> need to check what the mainline `mbigen?/mc13892` binding + `mxc_epdc` driver expects for i.MX50 EPD power (open question; compare with what the `linux-postmarketos-imx-ereader` fork does for `epd_pmic` on i.MX6)
  - [ ] EPDC: node is in `imx50.dtsi`? check; set `status = "okay"`; add `pinctrl_epdc` for the EPDC signal pads (D0-D7 = GPIO3_0..7, GDCLK 3_16, GDSP 3_17, GDOE 3_18, GDRL 3_19, SDCLK 3_20, SDOE 3_23, SDLE 3_24, SDSHR 3_26, BDR0 4_23, BDR1 4_24, SDCE0..2 4_25..27) using `MX50_PAD_EPDC_*__EPDC_*` names from `imx50-pinfunc.h`; panel timing = `ed050xxx_mode` 800x600 (vscan_holdoff 4, sdoed 10/20, sdoez 10/20, gdclk_hp 420, gdsp 20, gdoe 0, gdclk 11, num_ce 3). **Check the mainline mxc_epdc binding for the panel/timing properties** (Aura dts does NOT have an epdc display node — that support lived in the vendor kernel; the imx-ereader fork carries DRM epdc) — open item
  - [ ] i2c1: touchscreen — Mini is **zForce IR** (`neonode,zforce`), not Aura's `elan,ektf2132`. Use the Touch N905C PoC DT values as starting point: `reg = <0x50>`, `interrupts-extended = <&gpio5 15 IRQ_TYPE_EDGE_FALLING>`, `reset-gpios = <&gpio5 26 GPIO_ACTIVE_LOW>`, `irq-gpios = <&gpio5 15 GPIO_ACTIVE_LOW>`, `touchscreen-size-x = <800>`, `touchscreen-size-y = <600>`, pinctrl for GPIO5_15 + GPIO5_26 (`MX50_PAD_SD2_D7__GPIO5_15`, `MX50_PAD_SD3_D6__GPIO5_26` from PoC). Verify pins against `mx50_ntx_io.c` L1779/1786 before trusting
  - [ ] i2c2: drop TPS65185
  - [ ] i2c3: keep `netronix,ntxec` @0x43 system-power-controller, `INT = GPIO4_11` (Aura value; check `mx50_ntx_io.c` MSP_INT = GPIO4_11 per Touch DT `GPIO_MSP_INT`) + `pinctrl_ec`
  - [ ] storage: Mini has **internal SD on SD3, WiFi on SD2, no SD1**. So map like Aura but **without esdhc1**: `&esdhc2` = WiFi SDIO (8-bit? 4-bit + pwrseq/vmmc per `mmc_wifi_data`; pwrseq GPIO5_14 `GPIO_WIFI_RST`, vmmc GPIO4_12 `GPIO_WIFI_3V3` — same as Touch PoC), `&esdhc3` = **internal µSD** (mmcblk0! `root=/dev/mmcblk0p1`), `bus-width = <4>`, `non-removable`, `disable-wp`; SD1 left disabled/absent
  - [ ] PMIC mc13892 over CSPI (Touch PoC: `pmic: mc13892@0` on `&cspi`, `fsl,mc13xxx-uses-adc/rtc/touch`, leds) — bring over; check mainline imx50.dtsi has cspi node; regulators needed for EPD rails
  - [ ] uart2: keep `pinctrl_uart2` + `&uart2 okay` (console)
  - [ ] usbotg: `dr_mode = "peripheral"` (gadget) + usbphy0 vbus-detect `GPIO4_19`
  - [ ] add to `arch/arm/boot/dts/nxp/imx/Makefile`: `dtb-$(CONFIG_MACH_IMX50) += imx50-kobo-n705.dtb` (next to imx50-kobo-aura)
  - [ ] compile: `make ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf- imx50-kobo-n705.dtb` or `cpp -I ... | dtc -I dts -O dtb` (needs `imx50.dtsi`, `imx50-pinfunc.h`, `include/dt-bindings/{gpio,input,interrupt-controller,clock}` + `dt-bindings/input/linux-event-codes.h`)
  - [ ] validate: `dtc -I dtb -O dts imx50-kobo-n705.dtb` no warnings; `make dtbs_check` if tree available
  - [ ] `./pmb.sh` kernel pkg installs the dtb under `/boot/dtbs` via `dtbs_install` (already in `linux-postmarketos-imx-ereader`'s `package()`) + `deviceinfo_dtb="imx50-kobo-n705"`

- [ ] **3. Kernel package**
  - [ ] decide kernel source: `linux-postmarketos-imx-ereader` fork (`akemnade/linux` @ `8c68d420`, kernel 7.1.10) vs pure torvalds mainline
    - fork has DRM `mxc_epdc` + Kobo EPD patches (`dtbs_install`, modules `mxc_epdc_drm`, `tps6518x_*`, `tps65185`) — likely the fastest path for the Mini's EPDC
  - [ ] if fork: add `imx50-kobo-n705.dtb` to the fork tree (or via a `patch` in the device/kernel APKBUILD), or make a per-device `linux-kobo-n705` APKBUILD copying the shared one with `pkgname=linux-kobo-n705`, keep `source=`, add DTS patch
  - [ ] check `linux-postmarketos-imx-ereader/config-postmarketos-imx-ereader.armv7` has: `CONFIG_MACH_IMX50`/`ARCH_MX50`, `DRM_MXC_EPDC`/`mxc_epdc`, `TOUCHSCREEN_ZFORCE`, `MMC_MXC`, `REGULATOR_MC13XXX`, `MFD_MC13XXX_SPI`, `INPUT_GPIO_KEYS`, `LEDS_GPIO`, `NETRONIX_NTXEC`, RTC, `SERIAL_IMX`
  - [ ] `./pmb.sh checksum linux-kobo-n705` (or the shared pkg), `./pmb.sh build linux-kobo-n705`, `./pmb.sh kconfig check linux-kobo-n705` (fix via `./pmb.sh kconfig edit`)
  - [ ] (alternative fast loop) build out-of-tree with `envkernel.sh` from the pmbootstrap repo

- [ ] **4. Device package `device-kobo-n705`**
  - [ ] `deviceinfo`: `name="Kobo Mini"`, `manufacturer="Kobo"`, `codename="kobo-n705"`, `year="2012"`, `arch="armv7"`, `dtb="imx50-kobo-n705"`, `chassis="tablet"`, `screen_width="800"`, `screen_height="600"`, `drm="true"`, `getty="ttymxc0;115200"`, `partition_type="msdos"`, `flash_method="none"`, `external_storage="false"`, `no_framebuffer="true"`
    - [ ] add `append_dtb="true"`? -> **only if stock U-Boot is kept** (no `CONFIG_OF_LIBFDT` in U-Boot → kernel must carry the DTB). Decide: keep stock U-Boot (needs append_dtb, and boot from sector 2048 with U-Boot's own env) vs flash a modern u-boot (Clara-style boot.scr/extlinux). See image section
    - [ ] `deviceinfo_boot_part_start` / `generate_extlinux_config` only if replacing U-Boot (Clara uses 49152 + extlinux + u-boot.imx at sector 2 — module `sd_embed_firmware`)
  - [ ] `APKBUILD`: `depends="linux-kobo-n705 kobo-epdc-extractor postmarketos-base postmarketos-base-eink"` (+ `u-boot-...` if replacing), `makedepends="devicepkg-dev"`, source `deviceinfo` (+ `kernel-cmdline.conf` `console=ttymxc0,115200`; + `modules-initfs`: `mxc_epdc_drm tps6518x_hwmon tps6518x_regulator tps65185` if applicable)
  - [ ] `./pmb.sh checksum device-kobo-n705` && `./pmb.sh build device-kobo-n705`

- [ ] **5. UART bring-up** (depends on hardware soldering)
  - [ ] [~] find serial1/TX-RX-GND test pads on the Mini board (3.3 V TTL, 115200 8N1), wire USB-TTL adapter, GND common
  - [ ] `./pmb.sh build linux-kobo-n705` kernel installs dtb; flash image or boot test kernel; capture console
  - [ ] milestone: kernel log shows `imx50` board, `ttymxc0` console; reaches initramfs; `init=/bin/sh` works

- [ ] **6. Display**
  - [ ] check `linux-postmarketos-imx-ereader`'s EPDC patches: do they support i.MX50 EPDC rev (Aura note: "EPDC versions < 20" missing)? If not, port from `akemnade/linux`/vendor driver
  - [ ] panel node/timing `ed050xxx` 800x600 — in the EPDC binding (check `akemnade/linux` DT for Clara/H2O: `display` node, `panel-timing`, `epd-pmic` etc.)
  - [ ] waveform: `kobo-epdc-extractor` (extracts hidden sector from internal card -> `/lib/firmware/imx/epdc/`) — Mini waveform at SD sector 14336, FPL 0x06 (V220), 800x600. Confirm `extract-kobohidden`/`extract-waveform.sh` handles the N705 offset (Clara's is near the start of the card; Mini's is at sector 14336 = 7 MB — check the script's scanning logic)
  - [ ] milestone: DRM `card0` + fbcon text appears; `echo ... > /sys/class/graphics/fbcon/cursor_blink` off

- [ ] **7. Touch**
  - [ ] `neonode,zforce` binding — verify mainline zforce driver expects the DT props from the PoC (irq-gpios? touchscreen-size-*; mainline `zforce_ts` driver matches `neonode,zforce`) and that it multi-touches
  - [ ] milestone: evtest shows ABS_X/ABS_Y across 800x600

- [ ] **8. Peripherals** (later)
  - [ ] SDIO WiFi: internal SD2 chip (CyberTan/BCM43362 per Aura; **check Mini's `mmc_wifi_data`/board for chip**) + rtl8189fs only if Realtek
  - [ ] battery/charger (mc13892 ADC), suspend, LEDs, power key long-press, `ntxec` power-off
  - [ ] e-ink refresh tuning (DRM update modes, waveform modes)

- [ ] **9. Image assembly + flash**
  - [ ] `./pmb.sh install` (rootfs + boot files) -> `./pmb.sh export` -> `/tmp/postmarketOS-export/`
  - [ ] image layout (stock U-Boot path): MBR: p1 ext4 rootfs (type 83), (optional recovery p2), p3 FAT KOBOeReader; raw: hwcfg @1024 (copy from donor), **uImage (kernel+appended DTB) @2048**, waveform @14336 (already on card), logo @18432; cmdline `console=ttymxc0,115200 root=/dev/mmcblk0p1 rootfstype=ext4 rootwait rw`
    - or modern-U-Boot path (Clara-style): u-boot.imx @ sector 2, boot partition @ 49152 with extlinux.conf, kernel vmlinuz + dtb files
  - [ ] write via `dd` to the internal µSD (same dd on this host); keep the waveform sector intact (or rely on `kobo-epdc-extractor` from the card's hidden sector)
  - [ ] boot on device; watch UART

- [ ] **10. Upstream**
  - [ ] pmaports MR: `device-kobo-n705` + kernel changes (dtb + any patches), category `testing`
  - [ ] wiki page `Kobo Mini (kobo-n705)`; add i.MX50 to the Mainlining SoC table
  - [ ] kernel DTS patch upstream (dt-bindings `kobo,n705` compatible) — mind the pmOS AI policy when submitting
