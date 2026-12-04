#!/usr/bin/env python3
"""Verify the mainline MATLAB experiments and local documentation links."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import unquote, urlsplit

ROOT = Path(__file__).resolve().parents[1]
RUNS = (
    ("presumming_coarse3d", "presumming-coarse3d", "PRESUMMING_COARSE3D_COMPLETE",
     ("predictions.csv", "quality.csv", "costs.csv"),
     ("projections", "volume", "point_cuts", "pair_cuts")),
    ("air_ground_demo", "air-ground", "AIR_GROUND_COMPLETE",
     ("predictions.csv", "quality.csv", "costs.csv", "preview_timing.csv", "stress.csv"),
     ("profiles", "projections")),
    ("along_compare", "along-compare", "ALONG_COMPARE_COMPLETE",
     ("comparison.csv", "budget.csv", "ambiguity.csv", "noise.csv",
      "noise_summary.csv", "noise_tolerance.csv", "rate_distortion.csv",
      "baq.csv", "baq_summary.csv"),
     ("comparison", "noise", "ambiguity", "rate_distortion")),
    ("along_baq", "along-baq", "ALONG_BAQ_COMPLETE",
     ("compose.csv", "pareto_frontier.csv"), ("compose", "pareto")),
    ("error_model_check", "error-model", "ERROR_MODEL_COMPLETE",
     ("model_check.csv", "parametrisation.csv"), ("model",)),
    ("error_inject", "error-inject", "ERROR_INJECT_COMPLETE",
     ("injection.csv", "velocity_sweep.csv"), ("focus_loss",)),
    ("error_estimate", "error-estimate", "ERROR_ESTIMATE_COMPLETE",
     ("estimation.csv", "correction.csv", "image_domain.csv"), ("estimate",)),
    ("error_multi", "error-multi", "ERROR_MULTI_COMPLETE",
     ("multi_target.csv", "image_domain.csv"), ("multi_target",)),
    ("irf_selftest", "irf-selftest", "IRF_SELFTEST_COMPLETE",
     ("selftest.csv",), ("selftest",)),
    ("error_roll", "error-roll", "ERROR_ROLL_COMPLETE",
     ("phase_sweep.csv", "image_domain.csv"), ("roll",)),
    ("error_roll_fix", "error-roll-fix", "ERROR_ROLL_FIX_COMPLETE",
     ("correction.csv",), ("correction",)),
    ("error_roll_real", "error-roll-real", "ERROR_ROLL_REAL_COMPLETE",
     ("realistic.csv", "components.csv"), ("realistic",)),
    ("error_sensitivity", "error-sensitivity", "ERROR_SENSITIVITY_COMPLETE",
     ("sensitivity.csv",), ("sensitivity",)),
    ("error_yaw", "error-yaw", "ERROR_YAW_COMPLETE", ("yaw.csv",), ("yaw",)),
    ("error_vibration", "error-vibration", "ERROR_VIBRATION_COMPLETE",
     ("vibration.csv",), ("vibration",)),
    ("error_selfocus", "error-selfocus", "ERROR_SELFOCUS_COMPLETE",
     ("convergence.csv",), ("selfocus",)),
    ("ideal_params_test", "ideal-params-test", "IDEAL_PARAMS_TEST_COMPLETE",
     ("legal.csv", "illegal.csv"), ()),
    ("block_stream_test", "block-stream-test", "BLOCK_STREAM_TEST_COMPLETE",
     ("properties.csv",), ()),
    ("error_blockstride", "error-blockstride", "ERROR_BLOCKSTRIDE_COMPLETE",
     ("blockstride.csv",), ()),
    ("archive_test", "archive-test", "ARCHIVE_TEST_COMPLETE",
     ("properties.csv",), ()),
    ("error_ground_correction", "error-ground-correction",
     "ERROR_GROUND_CORRECTION_COMPLETE", ("ground_correction.csv",), ()),
    ("error_ground_focus", "error-ground-focus", "ERROR_GROUND_FOCUS_COMPLETE",
     ("focus.csv",), ("focus",)),
    ("ideal_test", "ideal-test", "IDEAL_TEST_COMPLETE", ("properties.csv",), ()),
    ("inject_test", "inject-test", "INJECT_TEST_COMPLETE", ("properties.csv",), ()),
    ("inject_spectrum_test", "inject-spectrum-test", "INJECT_SPECTRUM_TEST_COMPLETE",
     ("properties.csv",), ()),
    ("inject_propagate_test", "inject-propagate-test", "INJECT_PROPAGATE_TEST_COMPLETE",
     ("properties.csv",), ()),
    ("inject_audit_test", "inject-audit-test", "INJECT_AUDIT_TEST_COMPLETE",
     ("properties.csv",), ()),
    ("integration_e2e_test", "integration-e2e", "INTEGRATION_E2E_COMPLETE", ("e2e.csv",), ()),
)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def source_path(script):
    """Locate a script in either tree.

    The refactor moved everything to legacy/ and rebuilt the live modules under src/.
    Runs recorded against either location remain checkable, so the lookup tries both and
    the completion record decides which one produced the artifact.
    """
    for tree in ("src", "legacy"):
        candidate = ROOT / tree / f"{script}.m"
        if candidate.is_file():
            return candidate
    for candidate in (ROOT / "src").rglob(f"{script}.m"):   # subfolders
        return candidate
    return None


def check_run(script, directory, marker, tables, figures):
    folder = ROOT / "output" / directory
    located = source_path(script)
    if located is None:
        raise ValueError(f"{script}.m not found in src or legacy")
    source = sha256(located)
    metrics = json.loads((folder / "metrics.json").read_text())
    log = (folder / "run.log").read_text()
    lines = log.splitlines()
    if (metrics["source_sha256"] != source or source not in log
            or not any("执行：MATLAB" in line and f"{script}.m" in line
                       for line in lines[:4])
            or not lines or not lines[-1].startswith(marker)
            or re.search(r"错误使用|出错 |Error using|Error in ", log)):
        raise ValueError("source or completion record does not match")
    expected = set(tables) | {f"{name}.{ext}" for name in figures for ext in ("png", "pdf")}
    for name in sorted(expected):
        if (folder / name).stat().st_size == 0:
            raise ValueError(f"empty artifact: {name}")
    if script in {"air_ground_demo", "along_compare", "along_baq", "error_model_check", "error_inject", "error_estimate", "error_multi", "irf_selftest", "error_roll", "error_roll_fix", "error_roll_real", "error_sensitivity", "error_yaw", "error_vibration", "error_selfocus", "ideal_params_test", "block_stream_test",
                      "error_blockstride", "archive_test",
                      "error_ground_correction", "error_ground_focus"}:
        # A run that writes exactly one artifact encodes it as a JSON object rather
        # than a one-element array, so normalise before indexing.
        listed = metrics["artifacts"]
        if isinstance(listed, dict):
            listed = [listed]
        hashes = {item["name"]: item["sha256"] for item in listed}
        if hashes.keys() != expected or any(sha256(folder / name) != hashes[name] for name in expected):
            raise ValueError("artifact hashes do not match")

    helpers = {
        "air_ground_demo": (("ground_from_sums", "ground_sha256"),
                            ("sar_sha256", "hash_helper_sha256")),
        "irf_selftest": (("sar_irf", "helper_sha256"),),
        "error_roll": (("sar_irf", "helper_sha256"),),
        "error_roll_fix": (("sar_irf", "helper_sha256"),),
        "error_roll_real": (("sar_irf", "helper_sha256"),),
        "error_yaw": (("sar_irf", "helper_sha256"),),
        "error_vibration": (("sar_irf", "helper_sha256"),),
        "error_selfocus": (("sar_irf", "helper_sha256"),),
        "ideal_params_test": (("ideal/ideal_params", "ctor_sha256"),),
        "block_stream_test": (("block_stream", "stream_sha256"),
                              ("geometry_params", "ctor_sha256")),
        "archive_test": (("ideal/archive_type", "type_sha256"),
                         ("archive_correct", "correct_sha256"),
                         ("phase_estimate", "phase_sha256")),
    }.get(script, ())
    for helper, key in helpers:
        hp = ROOT / "src" / f"{helper}.m"
        if not hp.is_file():
            hp = ROOT / "legacy" / f"{helper}.m"
        if not hp.is_file():
            hp = ROOT / "src" / f"{helper}.m"    # helper may name a subfolder
        if sha256(hp) != metrics[key]:
            raise ValueError(f"source mismatch: {helper}")
    if "cache_sha256" in metrics:
        # The echo cache is an input to every error experiment. It was recorded but
        # never compared, so regenerating the cache left a dozen results silently
        # describing data that no longer exists.
        cache = Path("/Volumes/wangsr/Archive/w-band-sar-study/simulation/"
                     "presumming-coarse3d/complex_results.mat")
        if cache.is_file() and sha256(cache) != metrics["cache_sha256"]:
            raise ValueError("the upstream echo cache changed since this run")
    if script == "error_roll_real":
        # The amplitudes come from the attitude summary. Bind to the two numbers the
        # run actually used rather than to the whole file: adding an unrelated field
        # to the summary should not force a four minute re-run, but a change to the
        # roll statistics must.
        summary = json.loads((ROOT / "output/imu/summary.json").read_text())
        match = [r for r in summary["runs"] if r["file"] == metrics["flight"]]
        if len(match) != 1:
            raise ValueError("attitude summary no longer carries the flight used")
        source = match[0]
        if abs(source["straight"]["roll_std_rad"] - metrics["phi0_rad"]) > 1e-12:
            raise ValueError("survey roll used by the run has changed")
        rate = source["per_track"]["upper_rad"] / source["per_track"]["track_m"]
        if abs(rate - metrics["psi_rad_per_m"]) > 1e-12:
            raise ValueError("survey roll rate used by the run has changed")


def check_imu():
    """The attitude summary is generated data: bind it to its source and inputs.

    The workbooks are the only measured data in the repository, so their hashes are
    recorded in the summary rather than recomputed from a size or a timestamp.
    """
    folder = ROOT / "output" / "imu"
    summary = json.loads((folder / "summary.json").read_text())
    tool = sha256(ROOT / "tools" / "imu_stats.py")
    if summary["source_sha256"] != tool:
        raise ValueError("tools/imu_stats.py changed since the summary was written")
    log = (folder / "run.log").read_text()
    lines = log.splitlines()
    if (tool not in log
            or not any("执行：" in line and "tools/imu_stats.py" in line
                       for line in lines[:4])
            or not lines or lines[-1] != "IMU_STATS_COMPLETE"
            or "Traceback" in log):
        raise ValueError("source or completion record does not match")
    for run in summary["runs"]:
        source = ROOT / "data" / "imu" / run["file"]
        if sha256(source) != run["sha256"]:
            raise ValueError(f"input workbook changed: {run['file']}")
        if run["straight"]["roll_std_rad"] <= 0 or not run["straight"]["structure_function"]:
            raise ValueError(f"empty statistics for {run['file']}")
    recorded = {item["name"]: item["sha256"] for item in summary["artifacts"]}
    for name, digest in recorded.items():
        path = folder / name
        if not path.is_file() or path.stat().st_size == 0 or sha256(path) != digest:
            raise ValueError(f"artifact mismatch: {name}")


def main():
    errors = []
    for run in RUNS:
        try:
            check_run(*run)
            print(f"PASS {run[1]}")
        except (OSError, ValueError, KeyError, TypeError) as exc:
            errors.append(f"{run[1]}: {exc}")
    try:
        rtl_log = (ROOT / "output/iq-presum/simulation.log").read_text()
        for name in ("rtl/iq_presum.sv", "rtl/tb_iq_presum.sv", "rtl/iq_presum.ys",
                     "output/iq-presum/cells.json"):
            if f"{sha256(ROOT / name)}  {name}" not in rtl_log:
                raise ValueError(f"source or synthesis result mismatch: {name}")
        if not rtl_log.startswith("PASS iq_presum:"):
            raise ValueError("missing simulation result")
        print("PASS iq-presum")
    except (OSError, ValueError) as exc:
        errors.append(f"iq-presum: {exc}")
    try:
        check_imu()
        print("PASS imu-stats")
    except (OSError, ValueError, KeyError) as exc:
        errors.append(f"imu-stats: {exc}")
    # The truth check is a separate program because it is also useful on its own.
    for name, label in (("check_truth.py", "truth-free"),
                        ("check_classification.py", "classification")):
        result = subprocess.run([sys.executable, str(ROOT / "tools" / name)],
                                capture_output=True, text=True)
        if result.returncode == 0:
            print(f"PASS {label}")
        else:
            for line in (result.stdout + result.stderr).splitlines():
                errors.append(f"{label}: {line}")
    for doc in (ROOT / "README.md", ROOT / "AGENTS.md", ROOT / "docs/presumming-prd.md",
                ROOT / "docs/air-ground.md", ROOT / "docs/imu-data.md",
                ROOT / "docs/truth-free.md", ROOT / "docs/error-model.md",
                ROOT / "docs/osn-nav-500.md", ROOT / "docs/requirements.md", ROOT / "docs/parameters.md"):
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
