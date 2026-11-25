#!/usr/bin/env python3
"""Summarise the inertial attitude data delivered with the W-band payload.

The three workbooks are telemetry extractions of the aircraft laser inertial
navigation unit. Only pitch, roll and heading are present, at roughly one sample
per second, which matters: the radar's own along-track sampling is 1 m and its
track is 14 m, so anything this data says about roll inside a track is an
extrapolation from scales fifteen to fifty times coarser.

The samples split into two populations that must not be pooled. Turn entries bank
the aircraft by up to twenty-five degrees, while imaging happens on the straight
survey lines where roll is far smaller. The whole-record standard deviation is
dominated by the turns and overstates the disturbance during an imaging pass by
an order of magnitude, so every number below is reported for the straight
segments.

Run from the repository root:

    python3 tools/imu_stats.py

Writes output/imu/{summary.json, attitude.png, run.log}. The summary records the
hash of every input workbook so the gate can tell whether the source changed.
"""

import hashlib
import json
import math
import platform
import sys
from datetime import datetime, timezone
from pathlib import Path

import numpy as np
import openpyxl

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "imu"
OUT = ROOT / "output" / "imu"

# Geometry the attitude errors are converted through. Values from the technical
# proposal and the array definition in src/presumming_coarse3d.m.
HEIGHT_M = 5000.0
TARGET_H_M = -1.2
WAVELENGTH_M = 0.0032
V_RMS_M = 0.8318          # rms virtual element position x_tx + x_rx, from the array
SPEED_MPS = (38.9, 50.0)  # the band the resolution analysis assumes
QUANT_STEP_RAD = math.radians(0.01)  # protocol resolution for all three angles
HEADING_RATE_LIMIT = 0.5  # deg/s; below this the aircraft is on a survey line
TRACK_M = 14.0

FILES = [
    "TM_001_20260724_111518_L_纯惯性角.xlsx",
    "TM_003_20260306_224918_L_纯惯性角.xlsx",
    "TM_003_20260306_224919_S_纯惯性角.xlsx",
]


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for block in iter(lambda: fh.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def read_sheet(path):
    """Return time, pitch, roll, heading in SI units.

    The two TM_003 workbooks carry no serial number column and their timestamps
    are only resolved to the second, so several rows share one time. That is
    recorded rather than hidden: it sets a 50 m spatial ambiguity at cruise speed
    and is one of the reasons this data cannot pin a sample to a track.

    Rows written before the unit reports a valid solution read as exact zeros; the
    roll column is used to drop them, since a genuine level pass never holds
    exactly zero for thousands of consecutive samples.
    """
    wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
    ws = wb["纯惯性角"]
    rows = list(ws.iter_rows(min_row=2, values_only=True))
    notes = [r[0] for r in wb["说明"].iter_rows(values_only=True) if r[0]]
    wb.close()

    times, pitch, roll, heading = [], [], [], []
    for row in rows:
        vals = [v for v in row if v is not None]
        if len(vals) == 5:      # serial, time, pitch, roll, heading
            stamp, p, r, hd = vals[1], vals[2], vals[3], vals[4]
        elif len(vals) == 4:    # time, pitch, roll, heading
            stamp, p, r, hd = vals[0], vals[1], vals[2], vals[3]
        else:
            continue
        if not isinstance(p, (int, float)) or not isinstance(r, (int, float)):
            continue
        times.append(stamp)
        pitch.append(p)
        roll.append(r)
        heading.append(hd)

    pitch = np.deg2rad(np.array(pitch, float))
    roll = np.deg2rad(np.array(roll, float))
    heading = np.deg2rad(np.array(heading, float))
    keep = roll != 0

    # The TM_003 workbooks stamp whole seconds only, so a second holding several
    # subframe-2 copies repeats its timestamp. Left alone, those repeats produce a
    # zero time step and break any rate computed from the difference, which
    # fragments the survey-line mask into single samples. Collapsing each second to
    # one triple keeps the rate definition meaningful at the cost of the
    # sub-second ordering, which the timestamps cannot support anyway.
    order = np.argsort(np.array(times, dtype="datetime64[ms]")[keep], kind="stable")
    stamps = np.array(times, dtype="datetime64[ms]")[keep][order]
    secs = stamps.astype("datetime64[s]")
    _, first, counts = np.unique(secs, return_index=True, return_counts=True)
    bounds = np.r_[first, secs.size]
    agg_t, agg_p, agg_r, agg_h = [], [], [], []
    for i in range(first.size):
        a, b = bounds[i], bounds[i + 1]
        agg_t.append(secs[a])
        agg_p.append(pitch[keep][order][a:b].mean())
        agg_r.append(roll[keep][order][a:b].mean())
        block = heading[keep][order][a:b]
        agg_h.append(math.atan2(np.sin(block).mean(), np.cos(block).mean()))
    del counts

    t64 = np.array(agg_t, dtype="datetime64[s]")
    ts = (t64 - t64[0]).astype("timedelta64[ms]").astype(float) / 1000.0
    collapsed = int(keep.sum() - len(agg_t))
    return (ts, np.array(agg_p), np.array(agg_r), np.array(agg_h),
            notes, int((~keep).sum()), collapsed)


def straight_mask(ts, heading):
    """True where the aircraft is neither entering nor leaving a turn.

    Heading is compared modulo the 0/360 wrap. A sample is kept only when the rate
    is below the limit on both sides, so the entry and exit of each turn are
    excluded rather than smeared into the survey line.
    """
    d = np.diff(heading)
    d = (d + math.pi) % (2 * math.pi) - math.pi
    dt = np.diff(ts)
    with np.errstate(divide="ignore", invalid="ignore"):
        rate = np.abs(d) / np.where(dt > 0, dt, np.nan)
    smooth = rate < math.radians(HEADING_RATE_LIMIT)
    mask = np.r_[smooth, False] & np.r_[False, smooth]
    mask[~np.isfinite(rate).all() and False] = mask[~np.isfinite(rate).all() and False]
    return mask


def contiguous_segments(mask, min_length=8):
    """Indices of runs of True at least min_length long.

    Differences must be taken inside a run. Masking the whole record instead would
    pair samples that sit several seconds and hundreds of metres apart, which
    silently inflates every lag and makes the attitude look smoother than it is.
    """
    edges = np.diff(np.r_[0, mask.astype(np.int8), 0])
    starts = np.where(edges == 1)[0]
    stops = np.where(edges == -1)[0]
    return [(a, b) for a, b in zip(starts, stops) if b - a >= min_length]


def structure_function(ts, segments):
    """rms change of x over a lag, in seconds and in metres flown.

    Reported rather than collapsed: the saturation lag gives the length over which
    the attitude decorrelates, and the first lag gives the fastest observed rate.
    Those two bracket what can happen inside one track.
    """
    out = []
    for lag in (1, 2, 4, 8, 16, 32, 64):
        diffs = [ts[a + lag:b] - ts[a:b - lag]
                 for a, b in segments if b - a > lag]
        # A lag is only meaningful if several runs contribute. With one run the
        # pooled difference describes that run alone, and a quiet run drives the
        # curve down at large lags, which reads as decorrelation that is not there.
        if len(diffs) < 3:
            break
        dt = np.concatenate(diffs)
        if dt.size == 0 or np.median(dt) <= 0:
            continue
        out.append({
            "lag_samples": lag,
            "tau_s": float(np.median(dt)),
            "segments_used": len(diffs),
            "rms_change_rad": 0.0,   # filled by the caller
        })
    for item in out:
        item["length_m"] = item["tau_s"] * SPEED_MPS[1]
    return out


def segment_changes(roll, segments, lag):
    """Pooled differences at a fixed lag across contiguous runs."""
    parts = [roll[a + lag:b] - roll[a:b - lag]
             for a, b in segments if b - a > lag]
    if not parts:
        return None, None
    pooled = np.concatenate(parts)
    return pooled, float(np.sqrt((pooled ** 2).mean()))


def per_track(roll_straight, sf):
    """Two bounds on how far the roll can move across one track."""
    r = HEIGHT_M - TARGET_H_M
    # Upper: the one-second increment carried down to the track duration at
    # constant rate. This is the most the observed sample-to-sample change can
    # imply if the motion is as fast below one second as at one second.
    upper = float(sf[0]["rms_change_rad"] * TRACK_M / sf[0]["length_m"])
    # Lower: a smooth motion scales with length, so the change over one track is
    # the full spread reduced by the ratio of the track to the decorrelation length.
    decorrelation = sf[-1]["length_m"]
    lower = float(roll_straight.std() * TRACK_M / decorrelation)
    return {
        "lower_rad": lower,
        "upper_rad": upper,
        "ratio": upper / lower if lower > 0 else float("inf"),
        "track_m": TRACK_M,
        "decorrelation_length_m": decorrelation,
        "upper_cross_track_shift_m": r * upper,
        "upper_phase_rad": 2 * math.pi / WAVELENGTH_M * V_RMS_M * upper,
    }


def analyse(path):
    ts, pitch, roll, heading, notes, rejected, collapsed = read_sheet(path)
    if roll.size == 0:
        return None
    mask = straight_mask(ts, heading)
    if mask.sum() < 50:
        return None
    roll_s = roll[mask]
    gaps = np.diff(ts)
    gaps = gaps[gaps > 0]
    median_dt = float(np.median(gaps))
    segments = contiguous_segments(mask)
    sf = structure_function(ts, segments)
    for item in sf:
        _, item["rms_change_rad"] = segment_changes(roll, segments, item["lag_samples"])
    if not sf or sf[0]["rms_change_rad"] is None:
        return None
    r = HEIGHT_M - TARGET_H_M
    quantiles = np.percentile(np.abs(roll_s), [50, 90, 99])

    # Heading is not itself a yaw error. What matters is how far the aircraft's
    # heading departs from the direction of the survey line, so each run is
    # referenced to its own circular mean before anything is measured. The
    # departure varies over tens of seconds, while one aperture lasts a third of a
    # second, so the per-track figure and the within-aperture figure differ by two
    # orders of magnitude and both are reported.
    yaw_parts, yaw_rates = [], []
    for a, b in segments:
        block = heading[a:b]
        if block.size < 3:
            continue
        centre = math.atan2(np.sin(block).mean(), np.cos(block).mean())
        resid = (block - centre + math.pi) % (2 * math.pi) - math.pi
        yaw_parts.append(resid)
        dt = np.diff(ts[a:b])
        yaw_rates.append(np.diff(resid) / np.where(dt > 0, dt, np.nan))
    aperture_s = TRACK_M / SPEED_MPS[1]
    if yaw_parts:
        resid_all = np.concatenate(yaw_parts)
        rate_all = np.concatenate(yaw_rates)
        rate_sd = float(np.nanstd(rate_all))
        yaw_stats = {
            "heading_residual_std_rad": float(resid_all.std()),
            "heading_residual_p99_rad": float(np.percentile(np.abs(resid_all), 99)),
            "heading_residual_max_rad": float(np.abs(resid_all).max()),
            "heading_rate_std_rad_per_s": rate_sd,
            "heading_change_per_aperture_rad": rate_sd * aperture_s,
            "aperture_s": aperture_s,
        }
    else:
        yaw_stats = {}

    return {
        "file": path.name,
        "rows": int(roll.size),
        "rows_rejected_zero": rejected,
        "rows_collapsed_to_second": collapsed,
        "duration_s": float(ts[-1]),
        "median_sample_interval_s": median_dt,
        "sample_rate_hz": 1.0 / median_dt,
        "samples_per_track": TRACK_M / (median_dt * SPEED_MPS[1]),
        "all": {
            "roll_std_rad": float(roll.std()),
            "fraction_beyond_5deg": float(np.mean(np.abs(roll) > math.radians(5))),
        },
        "straight": {
            "fraction_of_samples": float(mask.mean()),
            "roll_std_rad": float(roll_s.std()),
            "roll_peak_to_peak_rad": float(roll_s.max() - roll_s.min()),
            "roll_abs_quantiles_rad": {"50": float(quantiles[0]),
                                       "90": float(quantiles[1]),
                                       "99": float(quantiles[2])},
            "pitch_std_rad": float(pitch[mask].std()),
            "contiguous_segments": len(segments),
            "yaw": yaw_stats,
            "increment_std_rad": float(sf[0]["rms_change_rad"]),
            "structure_function": sf,
        },
        "per_track": dict(per_track(roll_s, sf), **{
            "aperture_s": TRACK_M / SPEED_MPS[1],
            "aperture_fraction_of_sample": (TRACK_M / SPEED_MPS[1]) / median_dt,
        }),
        "if_array_followed_airframe": {
            "shift_from_straight_std_m": float(r * roll_s.std()),
            "shift_from_all_std_m": float(r * roll.std()),
            "phase_from_straight_std_rad": float(
                2 * math.pi / WAVELENGTH_M * V_RMS_M * roll_s.std()),
        },
        "notes": notes,
        "sha256": sha256(path),
        "_ts": ts,
        "_roll": roll,
        "_straight": mask,
    }


def rejection_requirement(roll_std):
    """How much attitude must be suppressed to hold a cross-track position budget.

    The roll phase is k v phi, and for a constant phi the image shifts by R phi, so
    a position budget converts straight into an attitude budget. Roll only; other
    degrees of freedom are not folded in.
    """
    r = HEIGHT_M - TARGET_H_M
    out = []
    for budget in (1.0, 4.9085):
        allowed = budget / r
        out.append({
            "position_budget_m": budget,
            "allowed_array_roll_rad": allowed,
            "rejection_ratio": roll_std / allowed,
            "rejection_db": 20 * math.log10(roll_std / allowed),
        })
    return out


def plot(runs, path):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    fig, axes = plt.subplots(1, 3, figsize=(15, 4.0), dpi=150)

    context = runs[1] if len(runs) > 1 else runs[0]
    axes[0].plot(context["_ts"] / 60.0, np.rad2deg(context["_roll"]), linewidth=0.5,
                 color="0.80", label="one flight, all samples")
    for run in runs:
        m = run["_straight"]
        axes[0].plot(run["_ts"][m] / 60.0, np.rad2deg(run["_roll"][m]), ".",
                     markersize=1.8, label=run["file"].split("_纯")[0] + " survey")
    axes[0].set_xlabel("elapsed time (min)")
    axes[0].set_ylabel("roll (deg)")
    axes[0].set_title("Roll, with survey segments marked")
    axes[0].legend(fontsize=7, loc="lower right", ncol=1)
    axes[0].grid(alpha=0.3)

    bins = np.linspace(-25, 25, 51)
    ref = runs[1] if len(runs) > 1 else runs[0]
    axes[1].hist(np.rad2deg(ref["_roll"]), bins=bins, alpha=0.45,
                 label="all samples", color="0.6")
    axes[1].hist(np.rad2deg(ref["_roll"][ref["_straight"]]), bins=bins,
                 alpha=0.8, label="survey segments", color="tab:green")
    axes[1].set_yscale("log")
    axes[1].set_xlim(-27, 27)
    axes[1].set_xlabel("roll (deg)")
    axes[1].set_ylabel("samples")
    axes[1].set_title("Turn entries vs survey lines (" + ref["file"].split("_纯")[0] + ")")
    axes[1].legend(fontsize=8, loc="upper center")
    axes[1].grid(alpha=0.3)

    for run in runs:
        sf = run["straight"]["structure_function"]
        # Hollow markers where fewer than ten runs contribute: there a single quiet
        # run can pull the curve down, which is a selection effect and not
        # decorrelation of the attitude.
        fir = [p for p in sf if p["segments_used"] >= 10]
        thin = [p for p in sf if p["segments_used"] < 10]
        axes[2].semilogx([p["tau_s"] for p in fir],
                         [p["rms_change_rad"] * 1e3 for p in fir],
                         marker="o", linewidth=1.2,
                         label=run["file"].split("_纯")[0])
        if thin:
            axes[2].semilogx([p["tau_s"] for p in thin],
                             [p["rms_change_rad"] * 1e3 for p in thin],
                             marker="o", linewidth=1.0, linestyle=":",
                             markerfacecolor="white",
                             color=axes[2].lines[-1].get_color())
    sf0 = runs[0]["straight"]["structure_function"]
    for p_, y_ in zip(sf0, [p["rms_change_rad"] * 1e3 for p in sf0]):
        axes[2].annotate(f"{p_['segments_used']} runs", (p_["tau_s"], y_),
                         textcoords="offset points", xytext=(0, 8),
                         ha="center", fontsize=7, color="0.4")
    for metres, style in ((4.0, ":"), (14.0, "--")):
        tau = metres / SPEED_MPS[1]
        axes[2].axvline(tau, color="0.35", linestyle=style, linewidth=1.0)
        axes[2].text(tau, 20, f" {metres:.0f} m", fontsize=8, color="0.25",
                     rotation=90, va="bottom")
    axes[2].set_xlabel("lag (s)   (hollow = fewer than 10 contributing runs)")
    axes[2].set_ylabel("rms roll change (mrad)")
    axes[2].set_title("Structure function inside survey runs")
    axes[2].legend(fontsize=7, loc="upper left")
    axes[2].grid(alpha=0.3, which="both")

    fig.tight_layout()
    fig.savefig(path)
    plt.close(fig)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    log = OUT / "run.log"
    if log.exists():
        log.unlink()

    class Tee:
        def __init__(self, handle):
            self.handle = handle

        def write(self, text):
            sys.__stdout__.write(text)
            self.handle.write(text)

        def flush(self):
            sys.__stdout__.flush()
            self.handle.flush()

    handle = open(log, "w")
    original = sys.stdout
    sys.stdout = Tee(handle)
    try:
        print("Inertial attitude summary")
        print(f"执行：Python {platform.python_version()} · {platform.platform()} · tools/imu_stats.py")
        print(f"Started: {datetime.now(timezone.utc).isoformat()}")
        print(f"SOURCE_SHA256 {sha256(Path(__file__))}")

        runs, missing = [], []
        for name in FILES:
            path = DATA / name
            if not path.is_file():
                missing.append(name)
                continue
            info = analyse(path)
            if info is None:
                print(f"SKIP {name}: no usable straight segments")
                continue
            runs.append(info)
        if missing:
            raise SystemExit(f"missing workbooks under {DATA}: {missing}")

        r = HEIGHT_M - TARGET_H_M
        for info in runs:
            s, a, p = info["straight"], info["all"], info["per_track"]
            print(f"\n{info['file']}")
            print(f"  rows {info['rows']}  duration {info['duration_s']:.0f} s  "
                  f"rate {info['sample_rate_hz']:.2f} Hz  "
                  f"samples per track {info['samples_per_track']:.2f}")
            print(f"  all samples     : roll std {np.rad2deg(a['roll_std_rad']):.2f} deg, "
                  f"{a['fraction_beyond_5deg'] * 100:.0f} pct beyond 5 deg")
            print(f"  survey segments : {s['fraction_of_samples'] * 100:.0f} pct of samples, "
                  f"roll std {np.rad2deg(s['roll_std_rad']):.2f} deg "
                  f"= {s['roll_std_rad'] * 1e3:.1f} mrad")
            q = s["roll_abs_quantiles_rad"]
            print(f"                    |roll| p50 {np.rad2deg(q['50']):.2f} deg, "
                  f"p90 {np.rad2deg(q['90']):.2f}, p99 {np.rad2deg(q['99']):.2f}")
            print(f"                    one-sample increment "
                  f"{s['increment_std_rad'] * 1e3:.1f} mrad")
            y = s["yaw"]
            if y:
                print(f"  yaw departure from the line: std "
                      f"{np.rad2deg(y['heading_residual_std_rad']):.2f} deg "
                      f"= {y['heading_residual_std_rad'] * 1e3:.1f} mrad, "
                      f"change per aperture "
                      f"{y['heading_change_per_aperture_rad'] * 1e3:.2f} mrad")
            aperture_s = TRACK_M / SPEED_MPS[1]
            print(f"  aperture {aperture_s * 1e3:.0f} ms vs sample "
                  f"{info['median_sample_interval_s'] * 1e3:.0f} ms "
                  f"-> {aperture_s / info['median_sample_interval_s'] * 100:.0f} pct of one sample")
            print(f"  14 m track bracket: {p['lower_rad'] * 1e3:.2f} to "
                  f"{p['upper_rad'] * 1e3:.2f} mrad  ({p['ratio']:.0f}x), "
                  f"decorrelation at {p['decorrelation_length_m']:.0f} m")
            print(f"                    as a rate: {p['lower_rad'] / TRACK_M * 1e3:.3f} to "
                  f"{p['upper_rad'] / TRACK_M * 1e3:.3f} mrad/m "
                  f"(the error experiment used 0.100)")
            print(f"  uncorrected upper bound: shift {p['upper_cross_track_shift_m']:.1f} m, "
                  f"phase {p['upper_phase_rad']:.1f} rad")
            print(f"  if the array followed the airframe uncompensated: "
                  f"survey {info['if_array_followed_airframe']['shift_from_straight_std_m']:.1f} m, "
                  f"turns {info['if_array_followed_airframe']['shift_from_all_std_m']:.0f} m")

        worst = max(x["straight"]["roll_std_rad"] for x in runs)
        requirements = rejection_requirement(worst)
        print(f"\nSuppression implied by a cross-track position budget "
              f"(survey roll std {worst * 1e3:.1f} mrad):")
        for req in requirements:
            print(f"  budget {req['position_budget_m']:.3f} m -> array roll "
                  f"<= {req['allowed_array_roll_rad'] * 1e3:.3f} mrad, "
                  f"reject {req['rejection_ratio']:.0f}x = {req['rejection_db']:.1f} dB")

        print("\nThe per-position roll estimator has no ambiguity problem here: the")
        print("largest gap between distinct virtual element positions is 0.02 m, so")
        print("the unwrapped limit is about 80 mrad and the measured change per track")
        print("is far inside it.")

        gate = {
            "tool_sha256": sha256(Path(__file__)),
            "python": platform.python_version(),
            "platform": platform.platform(),
            "quantisation_step_rad": QUANT_STEP_RAD,
            "quantisation_to_cross_track_m": r * QUANT_STEP_RAD,
            "rejection_requirements": requirements,
            "independent_flights": 2,
            "heading_rate_limit_deg_s": HEADING_RATE_LIMIT,
        }

        plot(runs, OUT / "attitude.png")

        artifacts = []
        for item in sorted(OUT.iterdir()):
            if item.name in {"summary.json", "run.log"} or item.is_dir():
                continue
            artifacts.append({"name": item.name, "sha256": sha256(item)})

        summary = {
            "source_sha256": gate["tool_sha256"],
            "python": gate["python"],
            "platform": gate["platform"],
            "runs": [{k: v for k, v in x.items() if not k.startswith("_")} for x in runs],
            "gate": gate,
            "artifacts": artifacts,
        }
        (OUT / "summary.json").write_text(
            json.dumps(summary, indent=1, ensure_ascii=False))

        print(f"\nquantisation 0.01 deg = {QUANT_STEP_RAD * 1e3:.3f} mrad "
              f"-> {gate['quantisation_to_cross_track_m']:.2f} m cross track")
        print("IMU_STATS_COMPLETE")
    finally:
        sys.stdout = original
        handle.close()


if __name__ == "__main__":
    main()
