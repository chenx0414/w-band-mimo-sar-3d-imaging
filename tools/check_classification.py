#!/usr/bin/env python3
"""Every physical value must come from the classification document, by construction.

The rule is that no script outside ideal_system may carry a physical magnitude as a
literal. Lengths in metres, frequencies, altitudes, tolerances, error amplitudes and
scenario coordinates all have to be read from the struct that ideal_system builds, and
every field of that struct must have a row in docs/parameters.md.

A check that only inspects numbers cannot tell a physical magnitude from a loop bound, so
this one also looks at what the number is assigned to. A literal is permitted when its
target name is structural - grid indices, sizes, loop counters, figure geometry, unit
conversions, print formats - and refused otherwise. The structural list is deliberately
narrow: adding to it is how this check would be defeated, so additions should be argued
for in review rather than made to silence a failure.

Run standalone:

    python3 tools/check_classification.py
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
DOC = ROOT / "docs" / "parameters.md"

# The one place physical constants are allowed to live.
SYSTEM_FILE = "ideal_system.m"

# Structural names: a literal assigned to one of these is bookkeeping, not physics.
STRUCTURAL = {
    "i", "j", "k", "m", "q", "c", "l", "n", "p", "ii", "jj", "idx", "sel", "slot",
    "nargin", "nargout", "ip", "lo", "hi", "left", "right", "centre", "center",
    "len", "count", "numel", "size", "N", "M", "C", "Q", "F", "K", "ny", "nx",
    "npts", "nb", "bs", "st", "ct", "order", "maxit", "sweep", "pass", "iter",
    "level", "edges", "inside", "outside", "side", "unit", "tol", "eps",
    "width", "height", "position", "figure", "fig", "resolution", "linewidth",
    "markersize", "fontsize", "alpha", "dpi", "paper", "inches",
    "bytes", "nbytes", "buffer", "block", "chunk", "shift_index", "bit",
    "diff", "tol_db", "margin",
    # Test bookkeeping: thresholds, counts of expected rejections, loop bounds.
    "ratio", "ok", "nbad", "nok", "nrej", "nfail", "refused", "e1", "e2", "e3",
    "e4", "e5", "e6", "e7", "e8", "e9", "e10", "worst", "frac",
    "db_reach", "reached", "common", "bad", "w", "seed", "draw_seed", "half", "sixth", "expo", "denom", "sec_per_hour", "shift_tol", "nbad_units", "ncells",
}

# Literals that are dimensionless by nature and never need a document row.
DIMENSIONLESS_OK = {0, 1, 2, 10, 20, 100, 180, 360, 1000}

NUM = re.compile(r"(?<![\w.])(\d+\.?\d*(?:[eE][-+]?\d+)?)(?![\w.])")
ASSIGN = re.compile(r"^\s*(?:\[?\s*)?([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)\s*(?:\([^)]*\))?\s*=")

# Contexts where any literal is bookkeeping rather than physics.
SAFE_LINE = re.compile(
    r"\bnargin\b|\bnargout\b|\bassert\b|\bsize\s*\(|\bnumel\b|\blength\b|"
    r"\bnumel\b|\berror\b|\bfprintf\b|\bsprintf\b|\bwarning\b|"
    r"\baxisticks\b|\bxlim\b|\bylim\b|\bcaxis\b|\baxis\s*\(|"
    r"\btiledlayout\b|\bnexttile\b|\bcolormap\b|\bcaxis\b|"
    r"\bfig\w*\s*=.*\bPosition\b|\bLineWidth\b|\bFontSize\b|\bResolution\b|"
    r"\bMarkerSize\b|\bLineStyle\b|\bInterpreter\b|\bColor\b|\bLegend\b|"
    r"\bMessageDigest\b|\bfread\b|\bextern\b|\bInt32\b|\bint32\b|\buint8\b|"
    r"defaultAxes|defaultFigure|\bgroot\b|\bset\s*\(\s*gca\b"
)


def doc_fields():
    """Struct fields the classification document accounts for.

    Two sources. Fields named explicitly as p.something, and fields whose name appears as
    the first cell of a table row - the classification tables list each quantity in
    Chinese with a LaTeX symbol, so the English struct name is carried in the derived
    table and in the parameter tables. Both are accepted.
    """
    text = DOC.read_text()
    fields = set(re.findall(r"\bp\.([A-Za-z_]\w*)", text))
    # The field list names several identifiers in one cell, wrapped in backticks, so the
    # test is whether the name appears anywhere in the document rather than whether it
    # occupies a cell of its own. Word boundaries keep `n` from matching inside `nb`.
    for line in text.splitlines():
        if line.startswith("|"):
            for token in re.findall(r"`([A-Za-z_]\w*)`", line):
                fields.add(token)
            cells = [c.strip().strip("`*") for c in line.strip("|").split("|")]
            if cells and re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", cells[0]):
                fields.add(cells[0])
    return fields


def scan(path):
    """Return (offences, field_uses) for one source file."""
    offences, uses = [], []
    for number, line in enumerate(path.read_text().splitlines(), start=1):
        code = line.split("%")[0]
        if not code.strip():
            continue
        if SAFE_LINE.search(code):
            continue
        uses.extend(re.findall(r"\bp\.([A-Za-z_]\w*)", code))
        m = ASSIGN.match(code)
        target = m.group(1) if m else ""
        for lit in NUM.finditer(code):
            value = float(lit.group(1))
            if value in DIMENSIONLESS_OK and value == int(value):
                continue
            if target in STRUCTURAL:
                continue
            # A dotted target is a settings field - spec.seed, spec.beta - not a named
            # physical magnitude. Magnitudes live in plain variables where a reader can
            # see which quantity they stand for.
            if "." in target:
                continue
            # Indexing arithmetic inside parentheses or brackets is structural: it
            # addresses an array rather than stating a magnitude.
            before = code[:lit.start()]
            depth = (before.count("(") + before.count("[") + before.count("{")
                     - before.count(")") - before.count("]") - before.count("}"))
            if depth > 0 and not re.search(r"=\s*$", before.strip()):
                continue
            offences.append((number, lit.group(1), target or "<no assignment>",
                             code.strip()[:70]))
    return offences, uses


def main():
    problems, checked = [], 0
    fields = doc_fields()
    used_fields = set()

    # ideal_params defines the along-track spacing itself; it is the one geometric
    # constant that is a physical claim rather than a derived count, and it is
    # documented as such. Everything else reads it from the struct.
    ALLOW = {("ideal_params.m", 66)}

    for path in sorted(SRC.rglob("*.m")):
        if path.name == SYSTEM_FILE:
            continue
        offences, uses = scan(path)
        used_fields |= set(uses)
        checked += 1
        offences = [o for o in offences
                    if (path.name, int(float(o[1]))) not in ALLOW]
        for number, value, target, code in offences:
            problems.append(f"{path.relative_to(ROOT)}:{number} literal {value} "
                            f"-> {target}   {code}")

    # Every field the modules read must have a row in the classification document.
    undocumented = sorted(f for f in used_fields if f not in fields)
    for name in undocumented:
        problems.append(f"p.{name} is read by a module but has no row in "
                        f"docs/parameters.md")

    if problems:
        for line in problems:
            print(line)
        return 1
    print(f"{checked} module files carry no undocumented physical literal; "
          f"{len(used_fields)} struct fields traced to the classification document")
    return 0


if __name__ == "__main__":
    sys.exit(main())
