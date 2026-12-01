#!/bin/bash
# RTL simulation of TKM-SOC1 with the FPGA memory emulator and a firmware image.
# Needs Icarus Verilog (>= 11) and Python 3. Exit code 0 = firmware reported PASS.
#   bash scripts/rtl_sim.sh            assembly self-test (sw/selftest/selftest.S)
#   bash scripts/rtl_sim.sh ctest      C program sw/c/ctest.c (needs a C toolchain, see build_c.sh)
#   WAVES=1 bash scripts/rtl_sim.sh    also keep build/sim/serv_soc.vcd for GTKWave
#   TIMEOUT_US=n                       simulated time limit (default 30 ms, 300 ms for C)
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
if [ -z "$1" ]; then
  bash "$ROOT/scripts/build_fw.sh" > /dev/null
  FW=$ROOT/sw/selftest/selftest_sim.hex; TIMEOUT_US=${TIMEOUT_US:-30000}
else
  bash "$ROOT/scripts/build_c.sh" "$1"
  FW=$ROOT/build/c/${1}_sim.hex; TIMEOUT_US=${TIMEOUT_US:-300000}   # compiled code is longer
fi
OUT=$ROOT/build/sim; mkdir -p "$OUT"; cd "$OUT"
iverilog -g2012 -I "$ROOT/rtl/serv_soc_wb" -DFW=\"$FW\" -DTIMEOUT_US=$TIMEOUT_US -s serv_soc_tb \
  -o serv_soc_rtl.vvp $(sed "s#^#$ROOT/rtl/#" "$ROOT/rtl/files.f") "$ROOT/fpga/spi_mem_emu.v" "$ROOT/tb/serv_soc_tb.v"
vvp -n serv_soc_rtl.vvp > rtl_sim.log
grep -E "test [0-9]+ started|GPIO|\*\*\*" rtl_sim.log | tail -14
[ "${WAVES:-0}" = 1 ] || rm -f serv_soc.vcd
grep -q '^\*\*\* PASS' rtl_sim.log
