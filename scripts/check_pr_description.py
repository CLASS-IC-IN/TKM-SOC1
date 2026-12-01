#!/usr/bin/env python3
"""
check_pr_description.py - CI check: a pull request must describe its change.

Reads the PR description from the environment variable PR_BODY (set by the workflow)
and fails when the "What does this change?" or "How was it tested?" section of the
template (.github/pull_request_template.md) is missing or left empty.
Template headings, <!-- hints --> and checklist lines do not count as text.

Local test:  PR_BODY="$(cat my_description.md)" python3 scripts/check_pr_description.py
"""
import os, re, sys

MIN_CHARS = {"what does this change": 30, "how was it tested": 10}

body = os.environ.get("PR_BODY", "") or ""
body = re.sub(r"<!--.*?-->", "", body, flags=re.S).replace("\r", "")

sections, current = {}, None
for line in body.split("\n"):
    h = re.match(r"\s*#+\s*(.*?)\s*\??\s*$", line)
    if h:
        current = h.group(1).lower().rstrip("?").strip()
        sections.setdefault(current, "")
        continue
    if re.match(r"\s*[-*]\s*\[[ xX]\]", line):       # checklist item from the template
        continue
    if current is not None:
        sections[current] += line.strip() + " "

problems = []
for name, need in MIN_CHARS.items():
    text = sections.get(name)
    if text is None:
        problems.append(f'section "{name}?" is missing')
    elif len(text.strip()) < need:
        problems.append(f'section "{name}?" is empty or too short (write at least a sentence)')

if problems:
    print("The pull request description is incomplete:")
    for p in problems:
        print("  -", p)
    print()
    print("Edit the description on GitHub (the '...' menu > Edit on the first comment) and fill")
    print("in the template: what the change does and why, and how you tested it.")
    print("The template is .github/pull_request_template.md. This check runs again after you save.")
    sys.exit(1)
print("PR description OK")
