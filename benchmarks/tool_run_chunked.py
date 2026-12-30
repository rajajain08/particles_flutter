#!/usr/bin/env python3
"""Runs the benchmark a few scenarios at a time, each batch in a freshly
launched app, and writes every result line to a log for tool_report.py.

    python3 tool_run_chunked.py results/raw.log            # everything
    python3 tool_run_chunked.py results/raw.log particles_flutter/

Use it instead of tool_run.sh when the machine cannot be watched: with the
screen locked macOS slows a window down to a few frames per second about
half a minute after it opens, so a full run in one launch measures the
throttle, not the scenes. Three scenarios fit in that half minute.

The app is built once (profile mode, Apple silicon only) and started with
BENCH_IDS for each batch. A batch whose frame rate collapsed without its
frames being slow is run again.

An idle machine also clocks its processor down: frame work that takes a
fraction of a millisecond then runs two to four times slower than it does
on a machine somebody is using (20,000 circles: 1.8 ms of UI time idle,
0.7 ms in use), and light scenes are slowed more than heavy ones. So the
runner keeps a few cores busy for the length of the run, which holds the
clock up and measures every scenario, of every package, at full speed.
BENCH_BUSY_CORES sets how many (default 4, 0 for none).
"""
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).parent
APP = HERE / "build/macos/Build/Products/Profile/particle_benchmarks.app/Contents/MacOS/particle_benchmarks"
BATCH = 3
ATTEMPTS = 4
BUSY_CORES = int(os.environ.get("BENCH_BUSY_CORES", "4"))


def build():
    env = dict(os.environ, FLUTTER_XCODE_ARCHS="arm64", FLUTTER_XCODE_ONLY_ACTIVE_ARCH="YES")
    subprocess.run(["flutter", "build", "macos", "--profile"], cwd=HERE, env=env, check=True)


def launch(env_extra, timeout):
    env = dict(os.environ, **env_extra)
    try:
        out = subprocess.run([str(APP)], env=env, capture_output=True, text=True, timeout=timeout)
        text = out.stdout + out.stderr
    except subprocess.TimeoutExpired as e:
        text = (e.stdout or b"").decode(errors="replace") if isinstance(e.stdout, bytes) else (e.stdout or "")
    return [line.split("flutter: ", 1)[-1].strip() for line in text.splitlines()]


def starved(result, refresh):
    """Far fewer frames than the display asks for, though each had time."""
    budget = 1000.0 / refresh
    slowest = max(result["build_ms"].get("p90", 0), result["raster_ms"].get("p90", 0))
    return result["fps"] < refresh * 0.9 and slowest < budget * 0.8


def keep_busy(count):
    """Starts [count] processes that do nothing but spin."""
    return [subprocess.Popen([sys.executable, "-c", "while True: pass"]) for _ in range(count)]


def main():
    log = pathlib.Path(sys.argv[1])
    prefixes = sys.argv[2:]
    build()
    spinners = keep_busy(BUSY_CORES)
    try:
        time.sleep(3)  # let the clock come up
        run(log, prefixes)
    finally:
        for spinner in spinners:
            spinner.kill()
        for spinner in spinners:
            spinner.wait()


def run(log, prefixes):
    ids = [line.split(" ", 1)[1] for line in launch({"BENCH_LIST": "1"}, 60) if line.startswith("BENCH_ID ")]
    if prefixes:
        ids = [i for i in ids if any(i.startswith(p) for p in prefixes)]
    if not ids:
        sys.exit("no scenarios")
    log.parent.mkdir(parents=True, exist_ok=True)
    refresh = None
    with log.open("w") as out:
        for start in range(0, len(ids), BATCH):
            batch = ids[start:start + BATCH]
            for attempt in range(1, ATTEMPTS + 1):
                lines = launch({"BENCH_IDS": ",".join(batch)}, 120)
                results = [json.loads(l[len("BENCH_RESULT "):]) for l in lines if l.startswith("BENCH_RESULT ")]
                if refresh is None and results:
                    # The display's rate: no scene can beat it, and the
                    # lightest ones reach it.
                    refresh = 120.0 if max(r["fps"] for r in results) > 75 else 60.0
                bad = len(results) != len(batch) or any(starved(r, refresh or 60.0) for r in results)
                if not bad or attempt == ATTEMPTS:
                    break
                print("retry %s (attempt %d)" % (", ".join(batch), attempt), flush=True)
                time.sleep(3)
            for line in lines:
                if line.startswith("BENCH_RESULT ") or line.startswith("BENCH_PAINT "):
                    out.write(line + "\n")
            out.flush()
            for r in results:
                print("%-52s fps %6.1f  ui %6.3f  gpu %6.3f%s" % (
                    r["id"], r["fps"], r["build_ms"].get("mean", 0), r["raster_ms"].get("mean", 0),
                    "  STARVED" if bad else ""), flush=True)
            time.sleep(1)
    print("done: %d scenarios -> %s" % (len(ids), log))


if __name__ == "__main__":
    main()
