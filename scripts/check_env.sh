#!/bin/bash
# Check that the tools needed for TKM-SOC1 are installed and say how to install what is missing.
#   bash scripts/check_env.sh
ok=1; c_ok=1
have() { command -v "$1" > /dev/null 2>&1; }
line() { printf '  %-34s %s\n' "$1" "$2"; }

if have apt-get; then PKG="sudo apt install"
elif have brew; then PKG="brew install"
elif have dnf; then PKG="sudo dnf install"
else PKG="(your package manager) install"; fi

echo "Required (assembly self-test simulation):"
if have python3; then line "python3" "ok   $(python3 --version 2>&1)"
else line "python3" "MISSING  ->  $PKG python3"; ok=0; fi
if have iverilog && have vvp; then
  v=$(iverilog -V 2>&1 | head -1 | grep -oE '[0-9]+\.[0-9]+' | head -1)
  if [ "${v%%.*}" -ge 11 ] 2>/dev/null; then line "iverilog (Icarus Verilog >= 11)" "ok   version $v"
  else line "iverilog (Icarus Verilog >= 11)" "TOO OLD (version $v) - install 11 or newer"; ok=0; fi
else
  [ "$PKG" = "brew install" ] && p=icarus-verilog || p=iverilog
  line "iverilog (Icarus Verilog >= 11)" "MISSING  ->  $PKG $p"; ok=0
fi

echo "For C programs (sw/c):"
lld=$(command -v ld.lld || ls /usr/bin/ld.lld-* 2>/dev/null | tail -1)
if have clang && [ -n "$lld" ] && clang --print-targets 2>/dev/null | grep -q riscv32; then
  line "C toolchain" "ok   clang + $(basename "$lld")"
elif have riscv64-unknown-elf-gcc; then
  line "C toolchain" "ok   riscv64-unknown-elf-gcc"
else
  if [ "$PKG" = "brew install" ]; then hint="brew install llvm lld   (then add $(brew --prefix 2>/dev/null)/opt/llvm/bin to PATH)"
  else hint="$PKG clang lld"; fi
  have clang && ! clang --print-targets 2>/dev/null | grep -q riscv32 && hint="$hint  (this clang has no RISC-V target)"
  line "C toolchain" "MISSING  ->  $hint"; c_ok=0
fi

echo "Optional:"
if have gtkwave; then line "gtkwave (waveform viewer)" "ok"
else line "gtkwave (waveform viewer)" "not found  ->  $PKG gtkwave"; fi
if have git; then line "git" "ok"
else line "git" "not found  ->  $PKG git"; fi

echo
if [ $ok = 1 ] && [ $c_ok = 1 ]; then echo "All set. Next:  bash scripts/rtl_sim.sh"
elif [ $ok = 1 ]; then echo "Ready for the assembly simulation (bash scripts/rtl_sim.sh). Install the C toolchain above for C programs."
else echo "Install the missing tools above, then run this check again."; exit 1; fi
