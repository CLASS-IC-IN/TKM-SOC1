#!/usr/bin/env python3
"""
rv32e_asm.py - minimal RV32E assembler for the serv_soc self-test firmware.

No RISC-V GCC is installed on this machine, so this tiny assembler covers exactly
what the self-test needs (RV32I base instructions, registers x0..x15 only).

  python3 rv32e_asm.py prog.S -o prog            ->  prog.hex (1 byte/line, $readmemh)
                                                     prog.bin (raw, for the FPGA loader)
                                                     prog.lst (listing)
  -D NAME=VALUE   define a constant usable in immediates (e.g. -D DELAY=4)

Syntax: one instruction per line, '#' comments, 'label:' lines, '.word expr',
'.equ NAME, expr'. Immediates may be numbers, constants, labels or simple
expressions (evaluated with Python, constants/labels in scope).
Pseudo-instructions: li, la, mv, nop, j, jr, ret, call, beqz, bnez, not, neg, seqz.
"""
import argparse, re, sys

REG = {f"x{i}": i for i in range(16)}
ABI = ["zero", "ra", "sp", "gp", "tp", "t0", "t1", "t2", "s0", "s1",
       "a0", "a1", "a2", "a3", "a4", "a5"]
REG.update({n: i for i, n in enumerate(ABI)})
REG["fp"] = 8

R_OPS = {"add": (0, 0), "sub": (0, 0x20), "sll": (1, 0), "slt": (2, 0), "sltu": (3, 0),
         "xor": (4, 0), "srl": (5, 0), "sra": (5, 0x20), "or": (6, 0), "and": (7, 0)}
I_ALU = {"addi": 0, "slti": 2, "sltiu": 3, "xori": 4, "ori": 6, "andi": 7}
SHIFT_I = {"slli": (1, 0), "srli": (5, 0), "srai": (5, 0x20)}
LOADS = {"lb": 0, "lh": 1, "lw": 2, "lbu": 4, "lhu": 5}
STORES = {"sb": 0, "sh": 1, "sw": 2}
BRANCH = {"beq": 0, "bne": 1, "blt": 4, "bge": 5, "bltu": 6, "bgeu": 7}


class AsmError(Exception):
    pass


def reg(t):
    t = t.strip().lower()
    if t not in REG:
        raise AsmError(f"bad register '{t}' (RV32E has x0..x15 only)")
    return REG[t]


def fits_signed(v, bits):
    return -(1 << (bits - 1)) <= v < (1 << (bits - 1))


def enc_r(f7, rs2, rs1, f3, rd, op=0x33):
    return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_i(imm, rs1, f3, rd, op):
    if not fits_signed(imm, 12):
        raise AsmError(f"I-immediate {imm} out of range")
    return ((imm & 0xFFF) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_s(imm, rs2, rs1, f3):
    if not fits_signed(imm, 12):
        raise AsmError(f"S-immediate {imm} out of range")
    imm &= 0xFFF
    return ((imm >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | ((imm & 0x1F) << 7) | 0x23


def enc_b(off, rs2, rs1, f3):
    if off & 1 or not fits_signed(off, 13):
        raise AsmError(f"branch offset {off} invalid")
    o = off & 0x1FFF
    return (((o >> 12) & 1) << 31) | (((o >> 5) & 0x3F) << 25) | (rs2 << 20) | (rs1 << 15) | \
           (f3 << 12) | (((o >> 1) & 0xF) << 8) | (((o >> 11) & 1) << 7) | 0x63


def enc_u(imm20, rd, op):
    return ((imm20 & 0xFFFFF) << 12) | (rd << 7) | op


def enc_j(off, rd):
    if off & 1 or not fits_signed(off, 21):
        raise AsmError(f"jump offset {off} invalid")
    o = off & 0x1FFFFF
    return (((o >> 20) & 1) << 31) | (((o >> 1) & 0x3FF) << 21) | (((o >> 11) & 1) << 20) | \
           (((o >> 12) & 0xFF) << 12) | (rd << 7) | 0x6F


def hi_lo(v):
    v &= 0xFFFFFFFF
    lo = v & 0xFFF
    if lo >= 0x800:
        lo -= 0x1000
    hi = ((v - lo) >> 12) & 0xFFFFF
    return hi, lo


def split_ops(s):
    return [p.strip() for p in s.split(",")] if s.strip() else []


def mem_operand(t):
    m = re.fullmatch(r"(.*)\((\w+)\)", t.strip())
    if not m:
        raise AsmError(f"expected imm(reg), got '{t}'")
    return (m.group(1).strip() or "0"), m.group(2)


def size_of(op, ops):
    if op in ("li", "la"):
        return 8          # always lui+addi so pass-1 sizes are fixed
    if op == "call":
        return 4          # jal ra, label
    return 4


def assemble(text, defines):
    lines = []
    for n, raw in enumerate(text.splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if line:
            lines.append((n, line, raw))
    syms = dict(defines)
    # pass 1: addresses
    pc, items = 0, []
    for n, line, raw in lines:
        while True:
            m = re.match(r"^([A-Za-z_.][\w.]*):\s*(.*)$", line)
            if not m:
                break
            syms[m.group(1)] = pc
            line = m.group(2).strip()
        if not line:
            continue
        op, _, rest = line.partition(" ")
        op = op.lower()
        ops = split_ops(rest)
        if op == ".equ":
            syms[ops[0]] = None  # resolved in pass 2 order
            items.append((n, op, ops, pc, raw))
            continue
        if op == ".org":
            items.append((n, op, ops, pc, raw))
            pc = None  # resolved below
            pc = int(eval(ops[0], {}, dict(syms)))
            continue
        items.append((n, op, ops, pc, raw))
        pc += 4 if op == ".word" else size_of(op, ops)
    # resolve .equ in order
    for n, op, ops, ipc, raw in items:
        if op == ".equ":
            syms[ops[0]] = int(eval(ops[1], {}, dict(syms)))
    ev = lambda e: int(eval(e, {}, dict(syms)))
    # pass 2: encode
    mem, listing = {}, []
    for n, op, ops, ipc, raw in items:
        try:
            words = encode(op, ops, ipc, ev)
        except AsmError as e:
            raise AsmError(f"line {n}: {e}\n    {raw.strip()}")
        except Exception as e:
            raise AsmError(f"line {n}: {e}\n    {raw.strip()}")
        for i, w in enumerate(words):
            a = ipc + 4 * i
            for b in range(4):
                mem[a + b] = (w >> (8 * b)) & 0xFF
            listing.append(f"{a:08x}: {w:08x}    {raw.strip() if i == 0 else ''}")
    return mem, listing, syms


def encode(op, ops, pc, ev):
    if op in (".equ", ".org"):
        return []
    if op == ".word":
        return [ev(ops[0]) & 0xFFFFFFFF]
    if op in R_OPS:
        f3, f7 = R_OPS[op]
        return [enc_r(f7, reg(ops[2]), reg(ops[1]), f3, reg(ops[0]))]
    if op in I_ALU:
        return [enc_i(ev(ops[2]), reg(ops[1]), I_ALU[op], reg(ops[0]), 0x13)]
    if op in SHIFT_I:
        f3, f7 = SHIFT_I[op]
        sh = ev(ops[2])
        if not 0 <= sh < 32:
            raise AsmError("shift amount out of range")
        return [enc_r(f7, sh, reg(ops[1]), f3, reg(ops[0]), 0x13)]
    if op in LOADS:
        imm, base = mem_operand(ops[1])
        return [enc_i(ev(imm), reg(base), LOADS[op], reg(ops[0]), 0x03)]
    if op in STORES:
        imm, base = mem_operand(ops[1])
        return [enc_s(ev(imm), reg(ops[0]), reg(base), STORES[op])]
    if op in BRANCH:
        return [enc_b(ev(ops[2]) - pc, reg(ops[1]), reg(ops[0]), BRANCH[op])]
    if op == "lui":
        return [enc_u(ev(ops[1]), reg(ops[0]), 0x37)]
    if op == "auipc":
        return [enc_u(ev(ops[1]), reg(ops[0]), 0x17)]
    if op == "jal":
        if len(ops) == 1:
            return [enc_j(ev(ops[0]) - pc, 1)]
        return [enc_j(ev(ops[1]) - pc, reg(ops[0]))]
    if op == "jalr":
        if len(ops) == 1:
            return [enc_i(0, reg(ops[0]), 0, 1, 0x67)]
        imm, base = mem_operand(ops[1])
        return [enc_i(ev(imm), reg(base), 0, reg(ops[0]), 0x67)]
    # pseudo-instructions
    if op in ("li", "la"):
        hi, lo = hi_lo(ev(ops[1]))
        rd = reg(ops[0])
        return [enc_u(hi, rd, 0x37), enc_i(lo, rd, 0, rd, 0x13)]
    if op == "mv":
        return [enc_i(0, reg(ops[1]), 0, reg(ops[0]), 0x13)]
    if op == "nop":
        return [enc_i(0, 0, 0, 0, 0x13)]
    if op == "not":
        return [enc_i(-1, reg(ops[1]), 4, reg(ops[0]), 0x13)]
    if op == "neg":
        return [enc_r(0x20, reg(ops[1]), 0, 0, reg(ops[0]))]
    if op == "seqz":
        return [enc_i(1, reg(ops[1]), 3, reg(ops[0]), 0x13)]
    if op == "j":
        return [enc_j(ev(ops[0]) - pc, 0)]
    if op == "call":
        return [enc_j(ev(ops[0]) - pc, 1)]
    if op == "jr":
        return [enc_i(0, reg(ops[0]), 0, 0, 0x67)]
    if op == "ret":
        return [enc_i(0, 1, 0, 0, 0x67)]
    if op == "beqz":
        return [enc_b(ev(ops[1]) - pc, 0, reg(ops[0]), 0)]
    if op == "bnez":
        return [enc_b(ev(ops[1]) - pc, 0, reg(ops[0]), 1)]
    raise AsmError(f"unknown instruction '{op}'")


def selfcheck():
    """Encodings checked against the RISC-V spec / GNU as output."""
    ev = lambda e: int(e, 0)
    cases = [("addi", ["x1", "x0", "1"], 0x00100093),
             ("lui", ["x15", "0x91000"], 0x910007B7),
             ("sw", ["x1", "0(x2)"], 0x00112023),
             ("lw", ["x3", "0(x2)"], 0x00012183),
             ("sub", ["x3", "x1", "x2"], 0x402081B3),
             ("srai", ["x5", "x6", "3"], 0x40335293),
             ("sb", ["x5", "-1(x8)"], 0xFE540FA3),
             ("lbu", ["x9", "3(x10)"], 0x00354483),
             ("jalr", ["x0", "0(x1)"], 0x00008067)]
    for op, ops, want in cases:
        got = encode(op, ops, 0, ev)[0]
        assert got == want, f"{op} {ops}: got {got:08x} want {want:08x}"
    assert encode("jal", ["x0", "0"], 0, ev)[0] == 0x0000006F
    assert encode("beq", ["x1", "x2", "8"], 0, ev)[0] == 0x00208463
    assert encode("bne", ["x1", "x2", "-4"], 0, ev)[0] == 0xFE209EE3
    assert encode("jal", ["x1", "2048"], 0, ev)[0] == 0x001000EF


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src")
    ap.add_argument("-o", "--out", required=True)
    ap.add_argument("-D", action="append", default=[])
    a = ap.parse_args()
    selfcheck()
    defines = {}
    for d in a.D:
        k, v = d.split("=", 1)
        defines[k] = int(v, 0)
    try:
        mem, listing, syms = assemble(open(a.src).read(), defines)
    except AsmError as e:
        sys.exit(f"{a.src}: {e}")
    size = (max(mem) + 4) & ~3
    data = bytes(mem.get(i, 0) for i in range(size))
    open(a.out + ".bin", "wb").write(data)
    with open(a.out + ".hex", "w") as f:
        f.write("\n".join(f"{b:02x}" for b in data) + "\n")
    with open(a.out + ".lst", "w") as f:
        f.write("\n".join(listing) + "\n")
    print(f"{a.out}: {size} bytes, {len(listing)} words")


if __name__ == "__main__":
    main()
