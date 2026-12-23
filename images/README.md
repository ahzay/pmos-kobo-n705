# images/

`kobosdimg.img` — public archive.org item `kobosdimg` ("Kobo Mini V4.37.21586 Image",
1,977,614,336 bytes). Donor SD image from another Kobo Mini. **Not tracked** (see
`.gitignore`).

## What's in it (checked 2026-12-23)

| offset | content |
|---|---|
| sector 1 | serial `SN-N705294002547` + `XIE_r5362_1209121832` |
| sectors 2-139 | U-Boot (`u-boot-2009.08`, build path `.../KrakenNetronix/...`) |
| sector 1024 | `HW CONFIG v1.3` — same 45 value bytes as our card (`bPCB 0x1b=27`, `bTouchType 4`, `bDisplayPanel 3`, `bRamSize 2`, ...); the 402-byte random tail after offset 110 is **zeros here** — confirms that tail is per-unit/not a model field and the kernel doesn't need it |
| sector 2048 | uImage `r7834_#619 Dec 22 15:29:00`, load `0x70008000` — byte-identical to the uImage on our card |
| sector 14336 | waveform, FPL byte +0x0d = **0x06** (V220), mode ver +0x10 = 3; our card had FPL 0x06 too (header differs in checksum/bytes but same platform) |
| 19456.. | MBR: p1 rootfs 256M ext4, p2 recoveryfs 256M ext4, p3 KOBOeReader FAT32 1.3G |

Note: 4.37.21586 is a newer firmware than our card's 4.26.16704 (rootfs content differs;
the uImage is the same build).
