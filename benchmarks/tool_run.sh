#!/usr/bin/env bash
# Runs the benchmark app on macOS in profile mode and prints one line per
# scenario. Extra arguments go to `flutter run` (e.g. --dart-define=ONLY=...).
#
#   ./tool_run.sh --dart-define=ONLY=particles_flutter/circles
#
# The two FLUTTER_XCODE_* settings build for Apple silicon only; Xcode 27's
# lipo rejects the universal-binary check of Flutter 3.44.
set -euo pipefail
cd "$(dirname "$0")"
FLUTTER_XCODE_ARCHS=arm64 FLUTTER_XCODE_ONLY_ACTIVE_ARCH=YES \
  flutter run -d macos --profile "$@" 2>&1 | tee "${BENCH_LOG:-/dev/null}" |
  grep -E "BENCH_|rror|Exception" | sed -E 's/^flutter: //' | python3 -c '
import sys, json
for line in sys.stdin:
    line = line.strip()
    if not line.startswith("BENCH_RESULT"):
        print(line); continue
    d = json.loads(line[len("BENCH_RESULT "):]); b = d["build_ms"]; r = d["raster_ms"]
    print("%-46s fps %6.1f  ui %6.3f (p99 %6.3f)  raster %6.3f (p99 %6.3f)  frames %d" % (
        d["id"], d["fps"], b.get("mean", 0), b.get("p99", 0), r.get("mean", 0), r.get("p99", 0), d["frames"]))
'
