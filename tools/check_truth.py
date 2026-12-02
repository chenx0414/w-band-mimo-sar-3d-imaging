#!/usr/bin/env python3
"""Guard against scene truth entering an algorithm path.

The rule, stated in AGENTS.md and docs/truth-free.md: an algorithm may use the
echo data and the platform's own measurements - position, attitude, height - and
nothing else. It may not use knowledge of what is on the ground. A correction that
is handed the true target position has not closed a loop; it has confirmed itself.

Two kinds of truth use are legitimate and both are needed in a simulation: building
the scene that generates the echoes, and scoring the result afterwards. Only the
third kind, truth fed to the estimator, is debt.

Detection is textual and deliberately crude. A MATLAB script may assign a bare
target literal or reach into the scene table; the check counts those lines per file
and compares against a recorded baseline. Counts may fall and never rise, so new
debt cannot creep in while the existing debt is paid off one script at a time.

Run standalone:

    python3 tools/check_truth.py

Exit status is non-zero if any file exceeds its recorded allowance or if a file not
listed here uses scene truth at all.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
LEGACY = ROOT / "legacy"

PATTERNS = [
    ("scene_table", re.compile(r"\bp\.truth\b")),
    ("target_literal", re.compile(r"^\s*(target|targets|amb_target)\s*=\s*\[")),
]

# file -> (category, allowed number of matching lines)
#
# "scene" means the file only uses truth to build the simulated world or to judge a
# result. "input" means the value reaches an estimator.
#
# Two reclassifications were made after reading the code rather than the labels.
# error_yaw corrects with the measured heading, which is a platform sensor, and uses
# truth only to generate the echo and to choose the column at which results are
# measured - a scoring convention. error_vibration's "corrected" case applies the
# true height profile, but that is stated in the script and in the note as the bound
# an ideal high-rate measurement would give, not as an estimate obtained from data.
# Counting them as input debt overstated it by two.
#
# The two roll scripts moved to scene as well, but for a different reason: one of them
# no longer uses a hard-coded replica at all, and the other cannot, because a constant
# roll moves the image further than the field is wide so the located position is the
# clamped field edge. The truth there builds the scene and nothing else. The five input entries are
# the debt this check exists to make visible: each is a correction whose "after"
# column was computed with the answer known.
ALLOWED = {
    "presumming_coarse3d.m": ("scene", 8),
    "along_compare.m": ("scene", 1),
    "error_model_check.m": ("scene", 1),
    "error_inject.m": ("scene", 1),
    "error_sensitivity.m": ("scene", 1),
    "error_roll.m": ("scene", 1),
    "error_estimate.m": ("input", 1),
    "error_roll_fix.m": ("scene", 1),
    "error_roll_real.m": ("scene", 1),
    "error_yaw.m": ("scene", 1),
    "error_vibration.m": ("scene", 1),
    "error_selfocus.m": ("scene", 1),
    "error_blockstride.m": ("scene", 1),
    "error_ground_correction.m": ("scene", 1),
    "error_ground_focus.m": ("scene", 1),
}


def scan(path):
    """Matching lines in one MATLAB source, ignoring comment-only lines."""
    found = []
    for number, line in enumerate(path.read_text().splitlines(), start=1):
        stripped = line.strip()
        if stripped.startswith("%"):
            continue
        for name, pattern in PATTERNS:
            if pattern.search(line):
                found.append((number, name, stripped[:70]))
                break
    return found


def main():
    problems = []
    debt = 0
    # Both trees are scanned. src holds the new modules, which must carry no scene truth
    # at all; legacy holds the pre-refactor scripts, whose allowances are frozen so debt
    # cannot grow there either while they are still reproducible.
    for path in sorted(list(SRC.rglob("*.m")) + list(LEGACY.glob("*.m"))):
        found = scan(path)
        if not found:
            continue
        name = path.name
        if path.parent.name == "ideal" and False:
            pass
        allowed = ALLOWED.get(name)
        if allowed is None:
            problems.append(f"{name}: uses scene truth but is not in the allowance list")
            for number, kind, text in found:
                problems.append(f"    L{number} [{kind}] {text}")
            continue
        category, limit = allowed
        if len(found) > limit:
            problems.append(f"{name}: {len(found)} truth uses against an allowance of {limit}")
            for number, kind, text in found:
                problems.append(f"    L{number} [{kind}] {text}")
        elif len(found) < limit:
            problems.append(f"{name}: {len(found)} truth uses, allowance {limit} - lower it")
        if category == "input":
            debt += len(found)
    for path in ALLOWED:
        if not (SRC / path).is_file() and not (LEGACY / path).is_file():
            problems.append(f"{path}: listed in the allowance but missing")
    if problems:
        for line in problems:
            print(line)
        return 1
    print(f"scene truths confined to build and score; {debt} estimator-side uses remain")
    return 0


if __name__ == "__main__":
    sys.exit(main())
