#!/usr/bin/env python3
"""Verify the two mainline MATLAB experiments and local documentation links."""
import hashlib
import json
from pathlib import Path
import re
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
RUNS = (
    ("presumming_coarse3d", "presumming-coarse3d", "PRESUMMING_COARSE3D_COMPLETE",
     ("predictions.csv", "quality.csv", "costs.csv"),
     ("projections", "volume", "point_cuts", "pair_cuts")),
    ("presumming_fine_audit", "presumming-fine-audit", "FINE_AUDIT_COMPLETE",
     ("predictions.csv", "operator_checks.csv", "pair_noise.csv"),
     ("ambiguity", "volume_projections", "pair_cut", "pair_noise")),
)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_run(script, directory, marker, tables, figures):
    folder = ROOT / "output" / directory
    source = sha256(ROOT / "src" / f"{script}.m")
    metrics = json.loads((folder / "metrics.json").read_text())
    log = (folder / "run.log").read_text()
    lines = log.splitlines()
    if (metrics["source_sha256"] != source or source not in log
            or not any("执行：MATLAB" in line and f"src/{script}.m" in line
                       for line in lines[:4])
            or not lines or not lines[-1].startswith(marker)
            or re.search(r"错误使用|出错 |Error using|Error in ", log)):
        raise ValueError("source or completion record does not match")
    expected = set(tables) | {f"{name}.{ext}" for name in figures for ext in ("png", "pdf")}
    for name in sorted(expected):
        if (folder / name).stat().st_size == 0:
            raise ValueError(f"empty artifact: {name}")
    if script == "presumming_fine_audit":
        hashes = {item["name"]: item["sha256"] for item in metrics["artifacts"]}
        if hashes.keys() != expected or any(sha256(folder / name) != hashes[name] for name in expected):
            raise ValueError("artifact hashes do not match")


def main():
    errors = []
    for run in RUNS:
        try:
            check_run(*run)
            print(f"PASS {run[1]}")
        except (OSError, ValueError, KeyError, TypeError) as exc:
            errors.append(f"{run[1]}: {exc}")
    for doc in (ROOT / "README.md", ROOT / "AGENTS.md", ROOT / "docs/presumming-prd.md"):
        for link in re.findall(r"\]\(([^)]+)\)", doc.read_text()):
            target = urlsplit(link.strip("<>"))
            if not target.scheme and target.path and not (doc.parent / unquote(target.path)).exists():
                errors.append(f"{doc.name}: missing link {link}")
    for tree in ("src", "docs", "tools", "references", "output"):
        for path in (ROOT / tree).rglob("*"):
            if path.is_file() and (path.suffix.lower() in {".mat", ".bin", ".h5", ".hdf5", ".zip"}
                                   or path.stat().st_size > 20 * 1024**2):
                errors.append(f"large data belongs on the external disk: {path.relative_to(ROOT)}")
    for error in errors:
        print(f"FAIL {error}")
    print(f"{len(errors)} failure(s)")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
