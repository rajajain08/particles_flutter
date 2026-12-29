#!/usr/bin/env python3
"""Turns the raw log of a benchmark run into results/<name>.json and
RESULTS.md.

    BENCH_LOG=results/raw_full.log ./tool_run.sh
    python3 tool_report.py results/raw_full.log 2026-12-30-macos-m4pro \
        "Apple M4 Pro, macOS 27.3, Flutter 3.44.2, profile mode"
"""
import json
import pathlib
import re
import sys

SCENES = {
    "circles": "N small circles drifting",
    "snow": "N snowflakes falling",
    "confetti": "N pieces of confetti in the air",
    "network": "N dots joined by lines when closer than 110 px",
    "fading": "N circles animating color, size and opacity",
    "glow": "N circles with a blurred halo",
    "fire": "ParticleEffect.fire",
    "emoji": "ParticleEffect.emoji",
    "fireworks": "ParticleEffect.fireworks",
    "images": "N image particles, three images mixed",
}
COMPARED = ["circles", "snow", "confetti", "network"]


def main():
    log, name, machine = sys.argv[1], sys.argv[2], sys.argv[3]
    here = pathlib.Path(__file__).parent
    versions = {"particles_flutter": "this repository"}
    for line in (here / "pubspec.yaml").read_text().splitlines():
        m = re.match(r"\s+([a-z_]+): (\d[\w.+-]*)\s*$", line)
        if m:
            versions[m.group(1)] = m.group(2)

    results = []
    for line in pathlib.Path(log).read_text().splitlines():
        m = re.search(r"BENCH_RESULT (\{.*\})", line)
        if m:
            results.append(json.loads(m.group(1)))
    for r in results:
        r["version"] = versions.get(r["package"], "")

    out = {"machine": machine, "results": results}
    (here / "results").mkdir(exist_ok=True)
    (here / "results" / f"{name}.json").write_text(json.dumps(out, indent=1) + "\n")

    # Measured frame rates wander a little around the display's rate.
    refresh = round(max(r["fps"] for r in results) / 10) * 10

    def row(r):
        ui, gpu = r["build_ms"]["mean"], r["raster_ms"]["mean"]
        fps = f'{r["fps"]:.0f}' + ("" if r["fps"] > refresh * 0.95 else " ⚠")
        label = r["package"] + (
            f' {r["version"]}' if r["package"] != "particles_flutter" else ""
        )
        return (
            f'| {label} | {r["count"]:,} | {ui:.2f} | {gpu:.2f} | '
            f'{ui + gpu:.2f} | {fps} | {r["note"]} |'
        )

    md = [
        "# Results",
        "",
        f"Measured on: {machine}. Window 1280×800 at 2x, display at "
        f"{refresh:.0f} Hz.",
        "",
        "UI and GPU are the mean time per frame on each thread, in "
        "milliseconds; total is their sum. ⚠ marks a scenario that could not "
        "keep up with the display.",
        "",
        "Raw numbers, with percentiles: "
        f"[`results/{name}.json`](results/{name}.json). How they are "
        "measured: [README.md](README.md).",
    ]
    for scene, what in SCENES.items():
        rows = [r for r in results if r["scene"] == scene]
        if not rows:
            continue
        md += ["", f"## {scene}", "", what + ".", ""]
        md += [
            "| Package | N | UI ms | GPU ms | Total ms | fps | Notes |",
            "|---|--:|--:|--:|--:|--:|---|",
        ]
        rows.sort(
            key=lambda r: (
                r["count"],
                r["build_ms"]["mean"] + r["raster_ms"]["mean"],
            )
        )
        md += [row(r) for r in rows]
    (here / "RESULTS.md").write_text("\n".join(md) + "\n")

    # A compact summary for the package README.
    print("Summary (total ms per frame):")
    for scene in COMPARED:
        counts = sorted({r["count"] for r in results if r["scene"] == scene})
        for count in counts:
            rows = sorted(
                (r for r in results if r["scene"] == scene and r["count"] == count),
                key=lambda r: r["build_ms"]["mean"] + r["raster_ms"]["mean"],
            )
            print(f"  {scene} {count}:")
            for r in rows:
                total = r["build_ms"]["mean"] + r["raster_ms"]["mean"]
                print(
                    f'    {r["package"]:28s} {total:6.2f}  '
                    f'(ui {r["build_ms"]["mean"]:.2f} + gpu '
                    f'{r["raster_ms"]["mean"]:.2f})  {r["fps"]:.0f} fps'
                )


if __name__ == "__main__":
    main()
