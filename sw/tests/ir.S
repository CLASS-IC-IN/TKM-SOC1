# ------------------------------------------------------------------------------------
# ir.S - test of the IR obstacle sensor peripheral (rtl/wb_ir/wb_ir.v, 0x9200_0000).
#   run:  bash scripts/rtl_sim.sh ir
#
# Needs the sensor model in tb/serv_soc_tb.v: pin high (no object) until 1.5 ms, then an
# object every 1 ms for 300 us, with three 1 us bounces on every edge.
#
#   test 1  reset values: CTRL = 1 (active low), DEBOUNCE = 10000, STATUS = RAW only
#   test 2  register write/read-back, and CTRL polarity flips DETECT
#   test 3  EVENT is write-1-to-clear, any write clears COUNT
#   test 4  first object: EVENT and DETECT set, COUNT = 1 (bounces filtered)
#   test 5  EVENT cleared while the object is still there stays clear
#   test 6  object leaves, next object arrives: COUNT = 2 exactly
#   test 7  DEBOUNCE = 0: the bounces now get through (COUNT jumps by more than 1)
#
# On the board (real sensor): build with  -D DELAY=5000  and pass a hand in front of
# the sensor twice within ~8 s of each wait (tests 4 and 6); test 7 depends on bounce.
# ------------------------------------------------------------------------------------
.equ GPIO,  0x91000000
.equ RAM,   0x01000000
.equ IR,    0x92000000
.equ RUN,   8
.equ PASS,  2
.equ FAIL,  4

# IR register offsets: STATUS 0, COUNT 4, CTRL 8, DEBOUNCE 12
# STATUS bits: RAW 1, DETECT 2, EVENT 4

_start:
    li   sp, RAM+0x800
    li   a5, GPIO               # a5 = GPIO base
    li   s1, RAM                # s1 = RAM base
    li   a0, IR                 # a0 = IR sensor base
    li   t0, RUN
    sw   t0, 0(a5)              # GPIO = RUN

# ---- test 1: reset values ----------------------------------------------------------
    li   a4, 1
    sw   a4, 4(s1)
    lw   t0, 8(a0)              # CTRL = 1 (active low)
    li   t2, 1
    bne  t0, t2, fail
    lw   t0, 12(a0)             # DEBOUNCE = 10000
    li   t2, 10000
    bne  t0, t2, fail
    lw   t0, 0(a0)              # pin high, no object: RAW = 1, DETECT = 0, EVENT = 0
    li   t2, 1
    bne  t0, t2, fail

# ---- test 2: write/read-back, polarity ---------------------------------------------
    li   a4, 2
    sw   a4, 4(s1)
    li   t0, 50                 # 5 us at 10 MHz: longer than a 1 us bounce
    sw   t0, 12(a0)
    lw   t1, 12(a0)
    bne  t1, t0, fail
    sw   x0, 8(a0)              # CTRL = 0: pin high now means "object"
    lw   t1, 8(a0)
    bnez t1, fail
    lw   t1, 0(a0)
    andi t1, t1, 2              # DETECT must be 1
    beqz t1, fail
    li   t0, 1                  # back to active low
    sw   t0, 8(a0)
    lw   t1, 0(a0)
    andi t1, t1, 2              # DETECT must be 0 again
    bnez t1, fail

# ---- test 3: clear EVENT (W1C) and COUNT (set by the polarity flip in test 2) ------
    li   a4, 3
    sw   a4, 4(s1)
    lw   t1, 0(a0)
    andi t1, t1, 4              # the 0 -> 1 DETECT edge in test 2 set EVENT
    beqz t1, fail
    li   t0, 4
    sw   t0, 0(a0)              # write 1 to EVENT: clear
    sw   x0, 4(a0)              # any write to COUNT: clear
    lw   t1, 0(a0)
    andi t1, t1, 4
    bnez t1, fail
    lw   t1, 4(a0)
    bnez t1, fail

# ---- test 4: first object -----------------------------------------------------------
    li   a4, 4
    sw   a4, 4(s1)
    call wait_event
    lw   t1, 0(a0)
    andi t1, t1, 2              # object still in front: DETECT = 1
    beqz t1, fail
    lw   a1, 4(a0)              # exactly one count despite three bounces
    li   t2, 1
    bne  a1, t2, fail

# ---- test 5: clearing EVENT while the object is present ------------------------------
    li   a4, 5
    sw   a4, 4(s1)
    li   t0, 4
    sw   t0, 0(a0)
    lw   t1, 0(a0)
    andi t1, t1, 4              # no new 0 -> 1 edge, so it stays clear
    bnez t1, fail

# ---- test 6: object leaves, next one arrives ----------------------------------------
    li   a4, 6
    sw   a4, 4(s1)
    call wait_clear
    call wait_event
    lw   t1, 4(a0)
    addi t2, a1, 1              # COUNT = previous + 1 (trailing-edge bounces filtered too)
    bne  t1, t2, fail

# ---- test 7: without debouncing the bounces are counted -------------------------------
    li   a4, 7
    sw   a4, 4(s1)
    sw   x0, 12(a0)             # DEBOUNCE = 0
    call wait_clear
    sw   x0, 4(a0)              # COUNT = 0
    li   t0, 4
    sw   t0, 0(a0)              # EVENT = 0
    call wait_event
    lw   t1, 4(a0)              # the leading edge bounced three times
    li   t2, 2
    blt  t1, t2, fail
    li   t0, 50                 # restore the debounce
    sw   t0, 12(a0)

# ---- all tests passed: signature, PASS, heartbeat ------------------------------------
pass:
    li   t0, 0x600DC0DE
    sw   t0, 0(s1)
    li   s0, RUN+PASS
heartbeat:
    xori s0, s0, 1
    sw   s0, 0(a5)
    li   t0, DELAY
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

# ---- wait until STATUS.EVENT = 1, or fail after 16 * DELAY polls -----------------------
wait_event:
    li   a3, DELAY
    slli a3, a3, 4
we_loop:
    lw   t0, 0(a0)
    andi t0, t0, 4
    bnez t0, we_done
    addi a3, a3, -1
    bnez a3, we_loop
    j    fail
we_done:
    ret

# ---- wait until STATUS.DETECT = 0 (object gone), or fail after 16 * DELAY polls --------
wait_clear:
    li   a3, DELAY
    slli a3, a3, 4
wc_loop:
    lw   t0, 0(a0)
    andi t0, t0, 2
    beqz t0, wc_done
    addi a3, a3, -1
    bnez a3, wc_loop
    j    fail
wc_done:
    ret
