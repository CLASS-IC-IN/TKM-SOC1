#!/bin/bash
# RTL simulation of TKM-SOC1 with the FPGA memory emulator and the self-test firmware.
# Needs Icarus Verilog (>= 11) and Python 3. Exit code 0 = self-test PASS.
#   bash scripts/rtl_sim.sh            run the simulation
#   WAVES=1 bash scripts/rtl_sim.sh    also keep build/sim/serv_soc.vcd for GTKWave
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
bash "$ROOT/scripts/build_fw.sh" > /dev/null
OUT=$ROOT/build/sim; mkdir -p "$OUT"; cd "$OUT"
iverilog -g2012 -I "$ROOT/rtl/serv_soc_wb" -DFW=\"$ROOT/sw/selftest/selftest_sim.hex\" -s serv_soc_tb \
  -o serv_soc_rtl.vvp $(sed "s#^#$ROOT/rtl/#" "$ROOT/rtl/files.f") "$ROOT/fpga/spi_mem_emu.v" "$ROOT/tb/serv_soc_tb.v"
vvp -n serv_soc_rtl.vvp > rtl_sim.log
grep -E "test [0-9]+ started|GPIO|\*\*\*" rtl_sim.log | tail -14
[ "${WAVES:-0}" = 1 ] || rm -f serv_soc.vcd
grep -q '^\*\*\* PASS' rtl_sim.log
