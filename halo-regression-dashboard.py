#!/usr/bin/env python3
"""
halo-regression-dashboard.py — Grok-Halo Regression Tracker

Port of Devin-Halo's regression dashboard for Grok Build native patterns.
Reads from .halo/passk/ (pass^k JSON) and benchmark results, tracks 10
dimensions over time, detects regressions, generates Markdown reports.

Usage:
  python3 halo-regression-dashboard.py \\
    --bench-dir <bench_dir> --passk-dir <passk_dir> \\
    --dash-dir <dash_dir> --report <report_path> --baseline-file <bl_path>

Modes:
  check (default) — alert-only output (empty = all green, watchdog-compatible)
  full — full report to stdout + file
  baseline-only — recompute baselines and exit

See --help for full argument list.
"""

import argparse
import json
import sys
import os
from datetime import datetime, timezone
from pathlib import Path

# ─── 10 Benchmark Dimensions (matches benchmark.sh) ───
DIMENSIONS = {
    "native_compat":    (15, "Native Compatibility",  "D1"),
    "workflow_quality": (15, "Workflow Quality",      "D2"),
    "evidence":         (10, "Evidence & Verify",     "D3"),
    "resilience":       (10, "Loop Resilience",       "D4"),
    "context":          (10, "Context Intelligence",  "D5"),
    "security":         (10, "Security & Safety",     "D6"),
    "multi_agent":      (5,  "Multi-Agent Depth",     "D7"),
    "structure":        (10, "Structural Integrity",  "D8"),
    "docs":             (5,  "Documentation",         "D9"),
    "testability":      (10, "Testability",           "D10"),
}

DIM_ORDER = [
    "native_compat", "workflow_quality", "evidence", "resilience",
    "context", "security", "multi_agent", "structure", "docs", "testability"
]

MAX_TOTAL = sum(v[0] for v in DIMENSIONS.values())  # 100


# ═══════════════════════════════════════════════════════════════
# DATA LOADING
# ═══════════════════════════════════════════════════════════════

def load_benchmarks(bench_dir):
    """Load all bench-*.json files sorted by timestamp."""
    results = []
    bench_path = Path(bench_dir)
    if not bench_path.exists():
        return results
    for f in sorted(bench_path.glob("bench-*.json")):
        try:
            with open(f) as fh:
                data = json.load(fh)
            results.append(data)
        except (json.JSONDecodeError, IOError):
            continue
    return results


def load_passk(passk_dir):
    """Load all passk-*.json files sorted by timestamp."""
    results = []
    passk_path = Path(passk_dir)
    if not passk_path.exists():
        return results
    for f in sorted(passk_path.glob("passk-*.json")):
        try:
            with open(f) as fh:
                data = json.load(fh)
            results.append(data)
        except (json.JSONDecodeError, IOError):
            continue
    return results


# ═══════════════════════════════════════════════════════════════
# BASELINE COMPUTATION
# ═══════════════════════════════════════════════════════════════

def compute_baselines(benchmarks, window):
    """
    Compute per-dimension baseline as the MAX of the last N runs.
    Using max (not avg) means a single great run sets the bar —
    any drop from the best is a regression to investigate.
    """
    if not benchmarks:
        return {}
    recent = benchmarks[-window:]
    baselines = {}
    for dim in DIM_ORDER:
        values = [r.get("dimensions", {}).get(dim, 0) for r in recent]
        baselines[dim] = max(values) if values else 0
    baselines["_total"] = max(r.get("total_score", 0) for r in recent)
    baselines["_window"] = len(recent)
    baselines["_computed_at"] = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    return baselines


def load_or_compute_baselines(benchmarks, baseline_file, window):
    """Load cached baselines or recompute if missing or stale."""
    baselines = {}
    if Path(baseline_file).exists():
        try:
            with open(baseline_file) as f:
                baselines = json.load(f)
        except (json.JSONDecodeError, IOError):
            pass
    needs_compute = (
        not baselines
        or baselines.get("_window", 0) < min(window, len(benchmarks))
    )
    if needs_compute:
        baselines = compute_baselines(benchmarks, window)
        try:
            with open(baseline_file, "w") as f:
                json.dump(baselines, f, indent=2)
        except IOError:
            pass
    return baselines


# ═══════════════════════════════════════════════════════════════
# REGRESSION DETECTION
# ═══════════════════════════════════════════════════════════════

def detect_regressions(benchmarks, baselines, tolerance):
    """
    Compare latest run against baselines. Return list of regressions.

    A dimension regresses if latest < baseline * (1 - tolerance).
    With tolerance=0, ANY drop from the high-water mark is flagged.
    """
    if not benchmarks or not baselines:
        return [], None
    latest = benchmarks[-1]
    latest_dims = latest.get("dimensions", {})
    latest_total = latest.get("total_score", 0)
    regressions = []

    for dim in DIM_ORDER:
        baseline_val = baselines.get(dim, 0)
        latest_val = latest_dims.get(dim, 0)
        threshold = baseline_val * (1.0 - tolerance)
        if baseline_val > 0 and latest_val < threshold:
            max_pts = DIMENSIONS[dim][0]
            drop_pct = ((baseline_val - latest_val) / baseline_val * 100) if baseline_val else 0
            regressions.append({
                "dimension": dim,
                "label": DIMENSIONS[dim][1],
                "code": DIMENSIONS[dim][2],
                "max_points": max_pts,
                "baseline": baseline_val,
                "latest": latest_val,
                "drop": baseline_val - latest_val,
                "drop_pct": round(drop_pct, 1),
            })

    # Total score regression
    total_regression = None
    baseline_total = baselines.get("_total", 0)
    if baseline_total > 0 and latest_total < baseline_total * (1.0 - tolerance):
        total_regression = {
            "baseline": baseline_total,
            "latest": latest_total,
            "drop": baseline_total - latest_total,
        }

    return regressions, total_regression


def detect_passk_regressions(passk_results):
    """
    Detect pass^k reliability regressions: scenarios that were
    pass^k=1 (reliable) but dropped to pass^k=0 (flaky) between
    consecutive runs.
    """
    if len(passk_results) < 2:
        return []
    prev = passk_results[-2]
    curr = passk_results[-1]
    regressions = []

    prev_scenarios = {s["name"]: s for s in prev.get("scenarios", [])}
    curr_scenarios = {s["name"]: s for s in curr.get("scenarios", [])}

    for name, curr_s in curr_scenarios.items():
        prev_s = prev_scenarios.get(name)
        if prev_s and prev_s.get("pass_k", 0) == 1 and curr_s.get("pass_k", 0) == 0:
            regressions.append({
                "scenario": name,
                "prev_reliability": prev_s.get("reliability_pct", 100),
                "curr_reliability": curr_s.get("reliability_pct", 0),
                "prev_runs": prev_s.get("runs", []),
                "curr_runs": curr_s.get("runs", []),
            })
    return regressions


# ═══════════════════════════════════════════════════════════════
# ASCII VISUALIZATION
# ═══════════════════════════════════════════════════════════════

def sparkline(values, width=20):
    """Render a tiny ASCII sparkline for a series of values."""
    if not values:
        return ""
    if len(values) == 1:
        return f"X ({values[0]})"
    lo = min(values)
    hi = max(values)
    blocks = "▁▂▃▄▅▆▇█"
    if hi == lo:
        return blocks[-1] * min(len(values), width) + f" ({values[-1]})"
    chars = []
    for v in values:
        idx = int((v - lo) / (hi - lo) * (len(blocks) - 1)) if hi > lo else 0
        idx = max(0, min(idx, len(blocks) - 1))
        chars.append(blocks[idx])
    return "".join(chars) + f" ({values[-1]})"


def passk_trend_chart(passk_results):
    """Render aggregate pass^k pct over time as sparkline."""
    if not passk_results:
        return "_(no pass^k data)_"
    values = [r.get("aggregate_pass_k_pct", 0) for r in passk_results]
    timestamps = [r.get("timestamp", "?")[:13] for r in passk_results]
    chart = sparkline(values, width=15)
    points = " -> ".join(f"{t[8:]}:{v}%" for t, v in zip(timestamps, values))
    return f"{chart}\n  {points}"


# ═══════════════════════════════════════════════════════════════
# REPORT GENERATION
# ═══════════════════════════════════════════════════════════════

def generate_report(
    benchmarks, passk_results, baselines, regressions,
    total_regression, passk_regressions, window, tolerance=0.0
):
    """Generate the full Markdown dashboard report."""
    now = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")
    lines = []
    L = lines.append

    L("# Halo Regression Detection Dashboard")
    L(f"_Generated: {now}_")
    L("")
    L("---")
    L("")

    if not benchmarks:
        L(":warning: No benchmark data found. Run `bash benchmark.sh` to collect data.")
        return "\n".join(lines)

    latest = benchmarks[-1]
    latest_total = latest.get("total_score", 0)
    L("## Summary")
    L("")

    if total_regression:
        L(
            f":red_circle: **REGRESSION DETECTED** — Total score dropped from "
            f"**{total_regression['baseline']}** to **{total_regression['latest']}** "
            f"(-{total_regression['drop']} pts)"
        )
    else:
        bl = baselines.get("_total", latest_total)
        L(
            f":green_circle: **STABLE** — Total score {latest_total}/{MAX_TOTAL} "
            f"(baseline: {bl})"
        )

    L(f"- Benchmark runs tracked: **{len(benchmarks)}**")
    L(f"- Baseline window: **last {window}** (high-water mark per dimension)")
    L(f"- Dimension regressions: **{len(regressions)}**")
    L(f"- pass^k reliability regressions: **{len(passk_regressions)}**")
    L(f"- Latest commit: `{latest.get('commit', 'unknown')}`")
    L("")

    # Dimension Breakdown
    L("## Dimension Breakdown")
    L("")
    L("| Code | Dimension | Latest | Baseline | Max | Status | Trend (last 20) |")
    L("|------|-----------|--------|----------|-----|--------|-----------------|")

    latest_dims = latest.get("dimensions", {})
    for dim in DIM_ORDER:
        max_pts, label, code = DIMENSIONS[dim]
        val = latest_dims.get(dim, 0)
        baseline = baselines.get(dim, val)
        is_regression = any(r["dimension"] == dim for r in regressions)
        if is_regression:
            status = ":red_circle: REGRESSION"
        elif val < max_pts:
            status = ":yellow_circle: below max"
        else:
            status = ":green_circle: max"
        series = [b.get("dimensions", {}).get(dim, 0) for b in benchmarks[-20:]]
        trend = sparkline(series, width=15)
        L(f"| {code} | {label} | {val}/{max_pts} | {baseline}/{max_pts} | {max_pts} | {status} | `{trend}` |")

    total_series = [b.get("total_score", 0) for b in benchmarks[-20:]]
    total_trend = sparkline(total_series, width=15)
    bl_total = baselines.get("_total", latest_total)
    L(
        f"| **Sum** | **TOTAL** | **{latest_total}/{MAX_TOTAL}** | "
        f"**{bl_total}/{MAX_TOTAL}** | "
        f"{MAX_TOTAL} | {':red_circle:' if total_regression else ':green_circle:'} | `{total_trend}` |"
    )
    L("")

    # Score History (compact table)
    L("## Score History")
    L("")
    L("| Timestamp | Total | D1 | D2 | D3 | D4 | D5 | D6 | D7 | D8 | D9 | D10 | Commit |")
    L("|-----------|-------|----|----|----|----|----|----|----|----|----|----|--------|")
    for b in benchmarks[-15:]:
        ts = b.get("timestamp", "?")
        ts_short = f"{ts[:8]} {ts[9:15]}" if len(ts) >= 15 else ts
        total = b.get("total_score", 0)
        d = b.get("dimensions", {})
        vals = [str(d.get(dim, 0)) for dim in DIM_ORDER]
        commit = b.get("commit", "?")[:8]
        L(f"| {ts_short} | {total} | {' | '.join(vals)} | `{commit}` |")
    L("")

    # Regression Details
    if regressions:
        L("## :red_circle: Dimension Regressions")
        L("")
        for r in regressions:
            L(f"### {r['code']} — {r['label']}")
            L(f"- Baseline: **{r['baseline']}/{r['max_points']}**")
            L(f"- Latest: **{r['latest']}/{r['max_points']}**")
            L(f"- Drop: **-{r['drop']} pts** ({r['drop_pct']:.1f}%)")
            L("")
    else:
        L("## :green_circle: No Dimension Regressions")
        L("All 10 dimensions at or above baseline.")
        L("")

    # pass^k Reliability
    L("## pass^k Reliability Trends")
    L("")
    chart = passk_trend_chart(passk_results)
    L(f"```\n{chart}\n```")
    L("")

    if passk_regressions:
        L("### :red_circle: pass^k Reliability Regressions")
        L("")
        L("| Scenario | Prev Reliability | Curr Reliability | Transition |")
        L("|----------|-----------------|-----------------|------------|")
        for r in passk_regressions:
            prev_runs = "->".join(str(x) for x in r["prev_runs"])
            curr_runs = "->".join(str(x) for x in r["curr_runs"])
            L(
                f"| {r['scenario']} | {r['prev_reliability']}% | "
                f"{r['curr_reliability']}% | "
                f"`{prev_runs}` -> `{curr_runs}` |"
            )
        L("")
    else:
        prev_note = ""
        if len(passk_results) >= 2:
            prev_agg = passk_results[-2].get("aggregate_pass_k_pct", 0)
            curr_agg = passk_results[-1].get("aggregate_pass_k_pct", 0)
            prev_note = f" (prev: {prev_agg}%, curr: {curr_agg}%)"
        L(f"### :green_circle: No pass^k Regressions{prev_note}")
        L("")

    # Per-Scenario pass^k History
    if passk_results:
        L("### Per-Scenario Reliability History")
        L("")
        recent_passk = passk_results[-5:]
        headers = " | ".join(
            r.get("timestamp", "?")[9:15] for r in recent_passk
        )
        L(f"| Scenario | {headers} |")
        L("|" + "---|" * (len(recent_passk) + 1))

        scenario_names = set()
        for r in recent_passk:
            for s in r.get("scenarios", []):
                scenario_names.add(s["name"])

        for name in sorted(scenario_names):
            cells = [name]
            for r in recent_passk:
                found = None
                for s in r.get("scenarios", []):
                    if s["name"] == name:
                        found = s
                        break
                if found:
                    pk = found.get("pass_k", 0)
                    rel = found.get("reliability_pct", 0)
                    icon = "PASS" if pk == 1 else "FLAKY"
                    cells.append(f"{icon} {rel}%")
                else:
                    cells.append("---")
            L("| " + " | ".join(cells) + " |")
        L("")

    # Baseline Info
    L("## Baseline Configuration")
    L("")
    L(f"- Baseline strategy: **max of last {window} runs** (high-water mark)")
    L(f"- Regression tolerance: **{tolerance * 100:.0f}%** (drop > {tolerance * 100:.0f}% flagged)")
    L(f"- Baseline computed: `{baselines.get('_computed_at', 'unknown')}`")
    L("")

    return "\n".join(lines)


# ═══════════════════════════════════════════════════════════════
# ALERT GENERATION
# ═══════════════════════════════════════════════════════════════

def generate_alert(benchmarks, regressions, total_regression, passk_regressions):
    """Generate compact alert text. Empty string = all green (watchdog-compatible)."""
    if not benchmarks:
        return ""

    latest = benchmarks[-1]
    latest_total = latest.get("total_score", 0)
    alerts = []

    if total_regression:
        alerts.append(
            f"REGRESSION: total {total_regression['baseline']}->"
            f"{total_regression['latest']} (-{total_regression['drop']}pts)"
        )

    for r in regressions:
        alerts.append(
            f"  {r['code']} {r['label']}: {r['baseline']}->{r['latest']} "
            f"(-{r['drop']}pts, {r['drop_pct']:.0f}%)"
        )

    for pr in passk_regressions:
        alerts.append(
            f"pass^k FLAKY: {pr['scenario']} "
            f"{pr['prev_reliability']}%->{pr['curr_reliability']}%"
        )

    if not alerts:
        return ""

    header = f"HALO REGRESSION ALERT — score {latest_total}/{MAX_TOTAL}"
    return header + "\n" + "\n".join(alerts)


# ═══════════════════════════════════════════════════════════════
# MAIN
# ═══════════════════════════════════════════════════════════════

def main():
    parser = argparse.ArgumentParser(description="Grok-Halo Regression Dashboard")
    parser.add_argument("--bench-dir", required=True, help="Directory with bench-*.json")
    parser.add_argument("--passk-dir", required=True, help="Directory with passk-*.json")
    parser.add_argument("--dash-dir", required=True, help="Output directory")
    parser.add_argument("--report", required=True, help="Path for regression-report.md")
    parser.add_argument("--baseline-file", required=True, help="Path for baselines JSON")
    parser.add_argument("--baseline-window", type=int, default=10)
    parser.add_argument("--regression-tolerance", type=float, default=0.0)
    parser.add_argument(
        "--mode", choices=["check", "full", "baseline-only"], default="check"
    )
    args = parser.parse_args()

    benchmarks = load_benchmarks(args.bench_dir)
    passk_results = load_passk(args.passk_dir)

    if args.mode == "baseline-only":
        baselines = compute_baselines(benchmarks, args.baseline_window)
        os.makedirs(args.dash_dir, exist_ok=True)
        with open(args.baseline_file, "w") as f:
            json.dump(baselines, f, indent=2)
        print(f"Baselines recomputed from {len(benchmarks)} runs "
              f"(window={args.baseline_window}):")
        print(json.dumps(baselines, indent=2))
        return

    baselines = load_or_compute_baselines(
        benchmarks, args.baseline_file, args.baseline_window
    )

    regressions, total_regression = detect_regressions(
        benchmarks, baselines, args.regression_tolerance
    )
    passk_regressions = detect_passk_regressions(passk_results)

    report = generate_report(
        benchmarks, passk_results, baselines, regressions,
        total_regression, passk_regressions, args.baseline_window,
        tolerance=args.regression_tolerance
    )

    os.makedirs(args.dash_dir, exist_ok=True)
    with open(args.report, "w") as f:
        f.write(report)

    if args.mode == "full":
        print(report)
    else:
        alert = generate_alert(benchmarks, regressions, total_regression, passk_regressions)
        if alert:
            print(alert)
            print(f"\nFull report: {args.report}")
        # else: silent (all green)


if __name__ == "__main__":
    main()
