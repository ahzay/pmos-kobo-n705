# pmos-kobo-n705

postmarketOS (mainline Linux) port attempt for the **Kobo Mini (N705)**, i.MX507.

- `docs/porting-guide.md` — postmarketOS porting workflow (saved from the wiki)
- `docs/hw-notes.md` — everything found in the Kobo GPL kernel / U-Boot for this board

## Device facts

| | |
|---|---|
| Model | Kobo Mini N705, PCB `E50612` (bPCB 27 -> `iHWID` 9) |
| SoC | Freescale i.MX507 (ARM Cortex-A8, 800 MHz) |
| Display | 5" Vizplex V110, 800x600, `ed050xxx_mode`, EPDC |
| Touch | Neonode zForce IR (I2C) |
| RAM | 128 MB |
| Storage | 2 GB internal microSD (SD3), no external slot |
| U-Boot | 2009.08 (stack sector offsets, hwcfg/waveform from SD) |

## Session history

- `session-transcript.md` — readable transcript of the original OpenCode session (user/assistant text + tool commands)
- `session-export.json` — raw `opencode session export` output (full message/tool/result records)
