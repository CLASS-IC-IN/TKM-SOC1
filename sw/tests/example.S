# ------------------------------------------------------------------------------------
# example.S - template for an extra assembly test. Copy it to sw/tests/<name>.S and
# replace the two example tests with your own checks.
#   run:  bash scripts/rtl_sim.sh <name>
#
# Reporting (the testbench checks this, see sw/tests/README.md):
#   each test:  write its number to RAM[4], jump to fail if a check is wrong
#   pass:       RAM[0] = 0x600DC0DE, GPIO = RUN+PASS, then toggle the heartbeat (bit 0)
#   fail:       RAM[0] = 0xBAD000nn (nn = test number), GPIO = RUN+FAIL
# ------------------------------------------------------------------------------------
.equ GPIO,  0x91000000
.equ RAM,   0x01000000
.equ RUN,   8
.equ PASS,  2
.equ FAIL,  4

_start:
    li   sp, RAM+0x800          # stack in RAM (if you call subroutines)
    li   a5, GPIO               # a5 = GPIO base
    li   s1, RAM                # s1 = RAM base
    li   t0, RUN
    sw   t0, 0(a5)              # GPIO = RUN

# ---- test 1: 3 + 4 = 7 ---------------------------------------------------------------
    li   a4, 1
    sw   a4, 4(s1)              # RAM[4] = test number
    li   t0, 3
    addi t1, t0, 4
    li   t2, 7
    bne  t1, t2, fail

# ---- test 2: store a byte, load it back sign-extended ----------------------------------
    li   a4, 2
    sw   a4, 4(s1)
    li   t0, 0x80
    sb   t0, 16(s1)
    lb   t1, 16(s1)
    li   t2, -128
    bne  t1, t2, fail

# ---- all tests passed: signature, PASS, heartbeat ------------------------------------
pass:
    li   t0, 0x600DC0DE
    sw   t0, 0(s1)
    li   s0, RUN+PASS
heartbeat:
    xori s0, s0, 1
    sw   s0, 0(a5)
    li   t0, DELAY              # set by the build: 3 in simulation
delay:
    addi t0, t0, -1
    bnez t0, delay
    j    heartbeat

fail:
    li   t0, 0xBAD00000
    or   t0, t0, a4
    sw   t0, 0(s1)
    li   t0, RUN+FAIL
    sw   t0, 0(a5)
fail_loop:
    j    fail_loop
