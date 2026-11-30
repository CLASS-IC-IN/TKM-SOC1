# TKM-SOC1 block diagrams (draw.io)

Each `*.drawio.svg` file is both the **image** and the **editable source**: it is a normal SVG
(shown by Markdown viewers, GitHub and browsers) with the complete draw.io diagram embedded.
Saving in draw.io updates the picture, so the source and the image cannot drift apart.

| File | Diagram |
|---|---|
| `01_system.drawio.svg` | bring-up system: host PC, FPGA board, level translators, chip |
| `02_soc_architecture.drawio.svg` | chip block diagram: pads, clock/reset, CPU subsystem, bus, SPI controller, GPIO |
| `03_serv_core.drawio.svg` | SERV core internals (bit-serial datapath) |
| `05_memory_map.drawio.svg` | memory map and address / chip-select decode |
| `06_fpga_emulator.drawio.svg` | `spi_mem_emu` FPGA memory emulator |

## Editing

Open the file directly — do not import or convert it:

* **draw.io desktop** (diagrams.net, Windows / macOS / Linux): File → Open → `*.drawio.svg`, edit, Save.
* **VS Code**: install the "Draw.io Integration" extension (hediet.vscode-drawio) and open the file.
* **Browser**: https://app.diagrams.net → Open existing diagram → the file; then File → Save
  (keep the `.drawio.svg` format so the picture is regenerated).

Conventions used in the diagrams:

| Element | Meaning |
|---|---|
| titled container | a hierarchy level (chip, FPGA board, CPU subsystem); moving it moves its contents |
| rounded box | functional block, bold first line = block / module name |
| chevron | chip or module pin (green = input, red = output) |
| cylinder | memory |
| thick line | 32-bit bus (Wishbone) |
| thin line + arrow | signal and its direction; double arrow = both directions |
| dashed | not built / optional / indirect |
| grey dashed box | block present in the source but disabled in this configuration |
