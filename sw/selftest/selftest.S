# ------------------------------------------------------------------------------------
# selftest.S - SERV RV32E proof-of-life self-test for the TKM-SOC1 chip.
# Assemble:  python3 ../rv32e_asm.py selftest.S -o selftest -D DELAY=5000
#
# Runs from the instruction memory (cs_flash, 0x0000_0000), uses the data memory
# (cs_ram, 0x0100_0000) and the GPIO register (0x9100_0000). Both memories are emulated
# by the bring-up FPGA.
#
# GPIO outputs:  bit0 heartbeat (toggles after PASS)   bit1 PASS
#                bit2 FAIL                             bit3 RUN (set at start)
# RAM signature: RAM[0] = 0x600DC0DE on pass, 0xBAD000nn on fail (nn = failing test)
#                RAM[4] = number of the last test started
# Test select:   RAM[12] (16 bits, read-only, served by the FPGA) bit n-1 = run test n.
#                0 = run all tests (also what plain RAM gives in simulation).
#                On the Boolean board these are switches SW2..SW11 = tests 1..10.
#                Bit 10 = fault injection (Boolean SW12): every selected test corrupts its
#                own result before checking it, so the first selected test must FAIL.
# ------------------------------------------------------------------------------------
.equ GPIO,  0x91000000
.equ RAM,   0x01000000
.equ RUN,   8
.equ PASS,  2
.equ FAIL,  4

_start:
    li   sp, RAM+0x800          # stack in the emulated RAM
    li   a5, GPIO               # a5 = GPIO base (kept for the whole test)
    li   s1, RAM                # s1 = RAM base
    li   t0, RUN
    sw   t0, 0(a5)              # GPIO = RUN
    lhu  gp, 12(s1)             # gp = test-select mask (bit n-1 = test n), bit 10 = fault
    srli tp, gp, 10
    andi tp, tp, 1              # tp = 1: inject a fault into every selected test
    andi gp, gp, 0x3FF
    bnez gp, have_mask
    li   gp, 0x3FF              # none selected -> all ten tests
have_mask:

# ---- test 1: x0 is hard-wired to zero, addi with negative immediate -----------------
test1:
    li   a4, 1
    andi t0, gp, 1
    beqz t0, test2       # switch off: skip
    sw   a4, 4(s1)
    addi x0, x0, 5
    bnez x0, fail
    li   t0, 5
    addi t1, t0, -7
    li   t2, -2
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t2, fail

# ---- test 2: add / sub ---------------------------------------------------------------
test2:
    li   a4, 2
    andi t0, gp, 2
    beqz t0, test3       # switch off: skip
    sw   a4, 4(s1)
    li   t0, 0x12345678
    li   a0, 0x11111111
    add  t1, t0, a0
    li   t2, 0x23456789
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t2, fail
    sub  t1, t0, a0
    li   t2, 0x01234567
    bne  t1, t2, fail
    sub  t1, a0, t0             # negative result
    li   t2, 0xFEDCBA99
    bne  t1, t2, fail

# ---- test 3: logic ops ---------------------------------------------------------------
test3:
    li   a4, 3
    andi t0, gp, 4
    beqz t0, test4       # switch off: skip
    sw   a4, 4(s1)
    li   t0, 0xF0F0F0F0
    li   a0, 0x0FF00FF0
    and  t1, t0, a0
    li   t2, 0x00F000F0
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t2, fail
    or   t1, t0, a0
    li   t2, 0xFFF0FFF0
    bne  t1, t2, fail
    xor  t1, t0, a0
    li   t2, 0xFF00FF00
    bne  t1, t2, fail
    andi t1, t0, 0x0FF
    li   t2, 0xF0
    bne  t1, t2, fail
    ori  t1, t0, 0x00F
    li   t2, 0xF0F0F0FF
    bne  t1, t2, fail
    xori t1, t0, -1             # = not
    li   t2, 0x0F0F0F0F
    bne  t1, t2, fail

# ---- test 4: shifts ------------------------------------------------------------------
test4:
    li   a4, 4
    andi t0, gp, 8
    beqz t0, test5       # switch off: skip
    sw   a4, 4(s1)
    li   t0, 0x80000001
    slli t1, t0, 4
    li   t2, 0x00000010
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t2, fail
    srli t1, t0, 4
    li   t2, 0x08000000
    bne  t1, t2, fail
    srai t1, t0, 4
    li   t2, 0xF8000000
    bne  t1, t2, fail
    li   a0, 31
    sll  t1, t0, a0
    li   t2, 0x80000000
    bne  t1, t2, fail
    srl  t1, t0, a0
    li   t2, 1
    bne  t1, t2, fail
    sra  t1, t0, a0
    li   t2, -1
    bne  t1, t2, fail

# ---- test 5: set-less-than -----------------------------------------------------------
test5:
    li   a4, 5
    andi t0, gp, 16
    beqz t0, test6       # switch off: skip
    sw   a4, 4(s1)
    li   t0, -5
    li   a0, 3
    slt  t1, t0, a0             # -5 < 3 signed   -> 1
    li   t2, 1
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t2, fail
    sltu t1, t0, a0             # big < 3 unsigned -> 0
    bnez t1, fail
    slti t1, a0, 4
    li   t2, 1
    bne  t1, t2, fail
    sltiu t1, a0, 3
    bnez t1, fail

# ---- test 6: lui / auipc -------------------------------------------------------------
test6:
    li   a4, 6
    andi t0, gp, 32
    beqz t0, test7       # switch off: skip
    sw   a4, 4(s1)
    lui  t1, 0xABCDE
    li   t2, 0xABCDE000
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t2, fail
here:
    auipc t1, 0
    la   t2, here
    bne  t1, t2, fail
here2:
    auipc t1, 1
    la   t2, here2+0x1000
    bne  t1, t2, fail

# ---- test 7: all six branch types, taken and not taken -------------------------------
test7:
    li   a4, 7
    andi t0, gp, 64
    beqz t0, test8       # switch off: skip
    sw   a4, 4(s1)
    li   t0, -1
    li   a0, 1
    beq  t0, a0, fail
    bne  t0, t0, fail
    blt  a0, t0, fail           # 1 < -1 signed: no
    bge  t0, a0, fail           # -1 >= 1 signed: no
    bltu t0, a0, fail           # 0xFFFFFFFF < 1 unsigned: no
    bgeu a0, t0, fail           # 1 >= 0xFFFFFFFF unsigned: no
    bnez tp, fail               # fault injection: a branch taken that should not be
    li   t1, 0
    beq  t0, t0, b1
    j    fail
b1: blt  t0, a0, b2
    j    fail
b2: bge  a0, t0, b3
    j    fail
b3: bltu a0, t0, b4
    j    fail
b4: bgeu t0, a0, b5
    j    fail
b5: bne  t0, a0, b6
    j    fail
b6:

# ---- test 8: jal / jalr (call + return through the stack) ----------------------------
test8:
    li   a4, 8
    andi t0, gp, 128
    beqz t0, test9       # switch off: skip
    sw   a4, 4(s1)
    li   a0, 20
    call times3                 # a0 = 60
    li   t2, 60
    xor  a0, a0, tp             # fault injection (tp = 1)
    bne  a0, t2, fail
    la   t0, times3
    li   a0, 7
    jalr ra, 0(t0)              # a0 = 21
    li   t2, 21
    bne  a0, t2, fail

# ---- test 9: loads / stores of all widths, sign extension ----------------------------
test9:
    li   a4, 9
    andi t0, gp, 256
    beqz t0, test10       # switch off: skip
    sw   a4, 4(s1)
    li   t0, 0x8899AABB
    sw   t0, 16(s1)
    lw   t1, 16(s1)
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t0, fail
    lb   t1, 16(s1)             # 0xBB -> sign-extended
    li   t2, 0xFFFFFFBB
    bne  t1, t2, fail
    lbu  t1, 19(s1)             # 0x88
    li   t2, 0x88
    bne  t1, t2, fail
    lh   t1, 18(s1)             # 0x8899 -> sign-extended
    li   t2, 0xFFFF8899
    bne  t1, t2, fail
    lhu  t1, 16(s1)             # 0xAABB
    li   t2, 0xAABB
    bne  t1, t2, fail
    li   t0, 0x5A
    sb   t0, 17(s1)             # 0x8899 5A BB
    li   t0, 0x1234
    sh   t0, 18(s1)             # 0x1234 5A BB
    lw   t1, 16(s1)
    li   t2, 0x12345ABB
    bne  t1, t2, fail

# ---- test 10: loops + memory: Fibonacci table in RAM, fib(15) = 610 ------------------
test10:
    li   a4, 10
    andi t0, gp, 512
    beqz t0, test11       # switch off: skip
    sw   a4, 4(s1)
    addi t0, s1, 32             # t0 -> fib table
    li   a0, 0
    sw   a0, 0(t0)
    li   a0, 1
    sw   a0, 4(t0)
    li   a1, 14                 # 14 more terms -> fib(2)..fib(15)
fib_loop:
    lw   a2, 0(t0)
    lw   a3, 4(t0)
    add  a2, a2, a3
    sw   a2, 8(t0)
    addi t0, t0, 4
    addi a1, a1, -1
    bnez a1, fib_loop
    lw   t1, 4(t0)              # last stored term = fib(15)
    li   t2, 610
    xor  t1, t1, tp             # fault injection (tp = 1)
    bne  t1, t2, fail

# ---- all selected tests passed ------------------------------------------------------
test11:
pass:
    li   t0, 0x600DC0DE
    sw   t0, 0(s1)
    li   s0, RUN+PASS           # s0 = current GPIO value
    sw   s0, 0(a5)
heartbeat:
    xori s0, s0, 1              # toggle bit0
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

# ---- subroutine: a0 = 3*a0, uses the stack ------------------------------------------
times3:
    addi sp, sp, -4
    sw   ra, 0(sp)
    slli t1, a0, 1
    add  a0, a0, t1
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret
