#!/bin/bash
# Run every firmware test on the chip RTL and print a summary. Exit code 0 = all passed.
#   bash scripts/run_tests.sh
# Runs: the self-test (sw/selftest/selftest.S), every sw/tests/*.S, and the C test
# (sw/c/ctest.c). The C test is skipped with a warning when no C toolchain is installed,
# unless REQUIRE_C=1 (as in CI).
ROOT=$(cd "$(dirname "$0")/.." && pwd)
results=(); fail=0
run() {   # <label> <rtl_sim argument>
  log=$ROOT/build/run_tests_$1.log; mkdir -p "$ROOT/build"
  if bash "$ROOT/scripts/rtl_sim.sh" $2 > "$log" 2>&1; then
    results+=("PASS  $1"); else results+=("FAIL  $1   (log: build/run_tests_$1.log)"); fail=1; fi
  tail -1 "$log"
}

run selftest ""
for t in "$ROOT"/sw/tests/*.S; do
  [ -e "$t" ] || continue
  n=$(basename "$t" .S); run "$n" "$n"
done
if bash "$ROOT/scripts/check_env.sh" 2>/dev/null | grep -q "C toolchain .*ok"; then
  run ctest ctest
elif [ "${REQUIRE_C:-0}" = 1 ]; then
  results+=("FAIL  ctest   (no C toolchain)"); fail=1
else
  results+=("SKIP  ctest   (no C toolchain: bash scripts/check_env.sh)")
fi

echo; echo "== summary"; printf '  %s\n' "${results[@]}"
exit $fail
