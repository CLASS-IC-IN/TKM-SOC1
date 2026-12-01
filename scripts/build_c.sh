#!/bin/bash
# Build a C program from sw/c/ for TKM-SOC1.
#   bash scripts/build_c.sh ctest           ->  build/c/ctest.hex/.bin      silicon (DELAY=5000)
#                                               build/c/ctest_sim.hex/.bin  simulation (DELAY=3)
#                                               .elf, and .lst when an objdump is available
# Toolchain, first one found:
#   clang + ld.lld        (Ubuntu/Debian: sudo apt install clang lld)
#   riscv64-unknown-elf-gcc (Ubuntu/Debian: sudo apt install gcc-riscv64-unknown-elf)
# or set CC (and LDFLAGS) yourself. The image format is the same as the assembly self-test.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
PROG=${1:?usage: build_c.sh <program>   (a file sw/c/<program>.c)}
SRC=$ROOT/sw/c
OUT=$ROOT/build/c
[ -f "$SRC/$PROG.c" ] || { echo "build_c: $SRC/$PROG.c not found"; exit 1; }
mkdir -p "$OUT"

LLD=$(command -v ld.lld || ls /usr/bin/ld.lld-* 2>/dev/null | sort -V | tail -1 || true)
if [ -n "$CC" ]; then
  :
elif command -v clang > /dev/null && [ -n "$LLD" ]; then
  CC="clang --target=riscv32-unknown-elf"; LDFLAGS="--ld-path=$LLD"
elif command -v riscv64-unknown-elf-gcc > /dev/null; then
  CC=riscv64-unknown-elf-gcc; LDFLAGS="-fno-tree-loop-distribute-patterns"
else
  echo "build_c: no RISC-V C toolchain found. Install one of:"
  echo "  sudo apt install clang lld                 (clang + LLVM linker)"
  echo "  sudo apt install gcc-riscv64-unknown-elf   (GNU toolchain)"
  exit 1
fi
OBJDUMP=$(command -v llvm-objdump || command -v riscv64-unknown-elf-objdump || true)

# SERV as built in TKM-SOC1: RV32E (16 registers), no M / C extension, no CSRs.
CFLAGS="-march=rv32e -mabi=ilp32e -Os -ffreestanding -fno-pic -mno-relax -fno-builtin -ffunction-sections -fdata-sections -Wall -Wextra"
build() {   # <output name> <delay>
  $CC $CFLAGS -DDELAY=$2 -nostdlib -T "$SRC/link.ld" $LDFLAGS -Wl,--gc-sections \
      -o "$OUT/$1.elf" "$SRC/crt0.S" "$SRC/$PROG.c" "$SRC/runtime.c"
  python3 "$SRC/elf2hex.py" "$OUT/$1.elf" -o "$OUT/$1"
  [ -z "$OBJDUMP" ] || "$OBJDUMP" -d "$OUT/$1.elf" > "$OUT/$1.lst"
}
build "$PROG"     5000
build "${PROG}_sim" 3
