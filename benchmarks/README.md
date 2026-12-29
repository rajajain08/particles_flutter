# Benchmarks

A small Flutter app that measures what one frame costs when a particle package animates N particles, for `particles_flutter` and for other packages from pub.dev.

**Latest results: [RESULTS.md](RESULTS.md).**

## What is measured

Each scenario fills a 1280×800 window with one scene (dark background, nothing else on screen), runs for two seconds to warm up, then records every frame for five seconds. The numbers come from Flutter's own [`FrameTiming`](https://api.flutter.dev/flutter/dart-ui/FrameTiming-class.html):

- **UI** (`buildDuration`): the Dart side of a frame — simulating the particles and recording the picture.
- **GPU** (`rasterDuration`): rasterising that picture on the raster thread.
- **fps**: frames actually produced per second. The display caps it (120 on a ProMotion Mac, 60 elsewhere), so two packages that both reach the cap are told apart by their millisecond numbers, not by fps.

The app runs in **profile mode**, which is how Flutter performance is meant to be measured; debug mode says little.

## Scenes

| Scene | What is on screen |
|---|---|
| `circles` | N small filled circles drifting in random directions |
| `snow` | N snowflakes falling |
| `fading` | N circles whose color, size and opacity animate over their lifetime |
| `glow` | N circles with a blurred halo |
| `network` | N dots joined by lines when closer than about 110 px |
| `confetti` | N spinning pieces of paper kept in the air by repeated bursts |

A package is only run on the scenes it is built for, set up the way its README recommends, with the number of particles on screen checked to match N. Anything that affects the comparison (a different shape, no rotation, a fixed size) is noted next to the scenario in `lib/scenes/<package>_scenes.dart` and printed with the result.

`flutter test test/particle_count_test.dart` is that check: it pumps every scenario and counts the shapes it paints and how many of them land inside the window.

## Running it

```sh
./tool_run.sh                                              # everything
./tool_run.sh --dart-define=ONLY=particles_flutter          # one package
./tool_run.sh --dart-define=ONLY=particles_flutter/circles  # one scene
./tool_run.sh --dart-define=PF_BATCHED=false                # particles_flutter without sprite batching
./tool_run.sh --dart-define=SNAPSHOT=true                   # also save a picture of every scenario
```

Packages are pinned in `pubspec.yaml`, so a result can be reproduced; bump a version there to measure a newer release.

The window has to stay visible while it runs: macOS stops producing frames for a hidden window. The app keeps its window above the others and measures a scenario again when its frame rate collapsed without the frames being slow (`BENCH_RETRY` in the output), but a locked screen or another Space will still stall it.

To publish a run: `BENCH_LOG=results/raw.log ./tool_run.sh`, then `python3 tool_report.py results/raw.log <name> "<machine>"` writes `results/<name>.json` and `RESULTS.md`.

On another platform: `flutter run --profile -d <device>`. Results are printed as `BENCH_RESULT {json}` lines.

## Reading the results

Timings depend on the machine, the display and the Flutter version, so compare numbers from one run on one machine with each other, not with numbers from somewhere else. The results quoted in the package README say what they were measured on.
