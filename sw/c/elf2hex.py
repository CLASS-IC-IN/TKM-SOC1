#!/usr/bin/env python3
"""
elf2hex.py - turn a linked C program (ELF) into the ROM image of TKM-SOC1.

  python3 elf2hex.py prog.elf -o prog   ->  prog.hex (1 byte/line, $readmemh, as rv32e_asm.py)
                                            prog.bin (raw, for the FPGA loader)

Every loadable segment is placed at its load (ROM) address, so the .data image that
crt0.S copies into RAM is included. Needs only Python 3 (no objcopy).
"""
import argparse, struct, sys

ROM_SIZE = 4096        # default spi_mem_emu ROM (ROM_AW = 12)
RAM_BASE = 0x01000000

ap = argparse.ArgumentParser()
ap.add_argument("elf")
ap.add_argument("-o", dest="out", required=True)
ap.add_argument("--rom-size", type=int, default=ROM_SIZE)
a = ap.parse_args()

e = open(a.elf, "rb").read()
if e[:4] != b"\x7fELF" or e[4] != 1 or e[5] != 1:
    sys.exit("elf2hex: not a 32-bit little-endian ELF file")
machine, = struct.unpack_from("<H", e, 18)
if machine != 0xF3:
    sys.exit("elf2hex: not a RISC-V ELF file")
phoff, = struct.unpack_from("<I", e, 28)
phentsize, phnum = struct.unpack_from("<HH", e, 42)

rom = bytearray()
ram_used = 0
for i in range(phnum):
    p_type, off, vaddr, paddr, filesz, memsz, _, _ = struct.unpack_from("<8I", e, phoff + i * phentsize)
    if p_type != 1:                       # PT_LOAD
        continue
    if vaddr >= RAM_BASE:
        ram_used += memsz
    if filesz == 0:
        continue                          # .bss: nothing to store
    if paddr + filesz > a.rom_size:
        sys.exit(f"elf2hex: program needs {paddr + filesz} bytes of ROM, only {a.rom_size} available")
    if len(rom) < paddr + filesz:
        rom.extend(bytes(paddr + filesz - len(rom)))
    rom[paddr:paddr + filesz] = e[off:off + filesz]

open(a.out + ".bin", "wb").write(rom)
with open(a.out + ".hex", "w") as f:
    f.writelines(f"{b:02x}\n" for b in rom)
print(f"{a.out}: ROM {len(rom)} bytes ({len(rom) // 4} words), RAM data+bss {ram_used} bytes")
