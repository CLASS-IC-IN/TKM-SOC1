# ------------------------------------------------------------------------------------
# ir_demo.S - IR obstacle sensor demo for the board (not a test: never reports PASS).
#
#   python3 sw/rv32e_asm.py sw/demo/ir_demo.S -o build/demo/ir_demo
#   -> build/demo/ir_demo.hex, set it as FW_FILE in fpga/arty_top.v (or add it to the
#      Vivado project and set FW_FILE to "ir_demo.hex"), rebuild, program.
#
# LEDs:  LD7 (RUN) on,  LD4 = object in front of the sensor (DETECT),
#        LD5 = toggles on every new object (EVENT).
# RAM[8] = number of objects seen (COUNT), shown as C= on the serial status line.
# ------------------------------------------------------------------------------------
.equ GPIO,  0x91000000
.equ RAM,   0x01000000
.equ IR,    0x92000000
.equ RUN,   8

_start:
    li   a5, GPIO
    li   s1, RAM
    li   a0, IR
    sw   x0, 4(a0)              # COUNT = 0
    li   t0, 4
    sw   t0, 0(a0)              # EVENT = 0
    li   s0, 0                  # s0 = LD5 state (bit 1)

loop:
    lw   t0, 0(a0)              # STATUS: bit1 DETECT, bit2 EVENT
    andi t1, t0, 4
    beqz t1, no_event
    li   t2, 4
    sw   t2, 0(a0)              # clear EVENT
    xori s0, s0, 2              # toggle LD5
no_event:
    andi t0, t0, 2
    srli t0, t0, 1              # DETECT -> bit 0 (LD4)
    or   t0, t0, s0
    ori  t0, t0, RUN
    sw   t0, 0(a5)
    lw   t1, 4(a0)              # COUNT -> RAM[8] for the status line
    sw   t1, 8(s1)
    j    loop
