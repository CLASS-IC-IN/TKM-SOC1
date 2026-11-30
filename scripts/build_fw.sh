#!/bin/bash
# Assemble the self-test firmware (needs only Python 3):
#   sw/selftest/selftest.hex      silicon image (~2 Hz heartbeat at 10 MHz)
#   sw/selftest/selftest_sim.hex  short delays, for simulation
set -e
cd "$(dirname "$0")/../sw/selftest"
python3 ../rv32e_asm.py selftest.S -o selftest     -D DELAY=5000
python3 ../rv32e_asm.py selftest.S -o selftest_sim -D DELAY=3
