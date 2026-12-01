## What does this change?
<!-- What the change does and why it is needed. Mention the issue it fixes, if any
     (e.g. "Fixes #12"). A CI check fails if this section is left empty. -->


## How was it tested?
<!-- Commands you ran and their result, e.g. "bash scripts/run_tests.sh: all PASS".
     A CI check fails if this section is left empty. -->


## Checklist
- [ ] `bash scripts/run_tests.sh` passes locally (self-test, `sw/tests/`, C test)
- [ ] Only source files are added: no `.hex`, `.bin`, `build/` outputs
- [ ] No foundry PDK data or anything derived from it (cell names, layouts, netlists of PDK
      cells, timing libraries, design rules) is included
- [ ] Documentation / diagrams updated if behaviour or interfaces changed
