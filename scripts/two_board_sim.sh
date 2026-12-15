#!/bin/bash
# Simulates the two-board bring-up: Arty A7 (chip, fpga/arty_chip_top.v) wired to the
# Boolean board (memory + clock/reset + IR + UART, fpga/boolean_host_top.v) with a wire
# delay each way. Exit code 0 = self-test PASS.
#   bash scripts/two_board_sim.sh                 5 MHz chip clock, 20 ns per wire
#   MODE=2 CABLE_NS=25 bash scripts/two_board_sim.sh   10 MHz (SW1), 25 ns per wire
#   MODE: 0 = 5 MHz, 1 = 1 MHz (SW0), 2 = 10 MHz (SW1)
#   TSEL=0x205 bash scripts/two_board_sim.sh   only tests 1, 3, 10 (switches SW2, SW4, SW11)
#   TSEL=0x404 EXPECT_FAIL=1 bash ...           test 3 + fault (SW12): must report FAIL
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"                       # relative paths: works when ROOT has spaces
bash scripts/build_fw.sh > /dev/null
MODE=${MODE:-0}; CABLE_NS=${CABLE_NS:-20}; TSEL=$((${TSEL:-0}))
TIMEOUT_US=${TIMEOUT_US:-$([ "$MODE" = 1 ] && echo 90000 || echo 30000)}
mkdir -p build/sim2
iverilog -g2012 -I rtl/serv_soc_wb -DFW=\"sw/selftest/selftest_sim.hex\" \
  -DMODE=$MODE -DTSEL=$TSEL $([ -n "$EXPECT_FAIL" ] && echo -DEXPECT_FAIL) -DCABLE_NS=$CABLE_NS -DTIMEOUT_US=$TIMEOUT_US -s two_board_tb -o build/sim2/two_board.vvp \
  $(sed "s#^#rtl/#" rtl/files.f) fpga/spi_mem_emu.v fpga/status_uart.v \
  fpga/arty_chip_top.v fpga/boolean_host_top.v tb/two_board_tb.v
vvp -n build/sim2/two_board.vvp > build/sim2/two_board.log
grep -E "chip clock|GPIO|\*\*\*" build/sim2/two_board.log | tail -8
grep -q '^\*\*\* PASS' build/sim2/two_board.log
