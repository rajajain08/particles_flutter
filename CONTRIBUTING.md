# Contributing to particles_flutter

Bug reports, ideas and pull requests are welcome. This page is the short version of how the project works.

## Layout

| Path | What it is |
|---|---|
| `particles_flutter/` | The package that is published to pub.dev |
| `particles_flutter/lib/` | The library. `src/particles_engine.dart` is the engine, `src/presets/` the ready-made effects, `src/painters/` the drawing code |
| `particles_flutter/test/` | The test suite |
| `particles_flutter/tool/` | Scripts that render the README previews and a Dart-side micro-benchmark |
| `particles_flutter/example/` | The playground app, deployed as the live demo |
| `benchmarks/` | An app that measures frame times for this package and others |

## Getting set up

```sh
cd particles_flutter
flutter pub get
flutter test                 # the whole suite, about ten seconds
flutter analyze              # must print "No issues found!"
dart format lib test tool    # the code is kept formatted
```

The package is developed on the Flutter version pinned in `.github/workflows/ci.yml`; CI also runs the tests on the newest stable and compiles the library on the oldest Flutter the pubspec allows, so check that an API you reach for exists there.

The tests run with leak tracking on (`test/flutter_test_config.dart`): a test that leaves a ticker, controller, picture or image undisposed fails.

## Making a change

1. **Open an issue first for anything bigger than a fix**, so the design can be agreed before the work is done.
2. **Write the test with the change.** A bug fix comes with a test that fails without it. A new option comes with tests for what it does, not only that it does not throw.
3. **Document what is public.** The analyzer enforces a doc comment on every public member; write it for someone who has not read the code, and include a short example for anything a user constructs.
4. **Keep 3.x code working.** People depend on this package: an existing constructor, parameter or default does not change meaning in a minor release. If behaviour has to change, say so in `CHANGELOG.md` under "Changed".
5. **Look at it.** For anything visual, render it and look:

   ```sh
   PREVIEW_ONLY=snow flutter test tool/render_previews.dart   # frames in build/previews/snow/
   cd example && flutter run -d chrome                        # the playground
   ```

6. **Measure it if it is about speed.** `flutter test tool/benchmark.dart` times the Dart side; `benchmarks/` measures real UI and GPU frame times (see its README).
7. **Update the docs that mention it**: `README.md` (the copy in the repository root is kept identical to `particles_flutter/README.md`; a test checks it), `CHANGELOG.md`, and `example/web/llms-full.txt`, the reference written for AI coding assistants.

## Pull requests

- One topic per pull request, with a description of what changes for a user of the package.
- CI must be green: format, analyze, tests on both Flutter versions, and the web build of the example.
- Screenshots or a short recording help a lot for visual changes.

## Reporting a bug

The most useful report has a few lines of code that show the problem, what you expected, what happened instead, and the output of `flutter --version`. If it only happens on one platform or device, say which.

## Licence

By contributing you agree that your contribution is licensed under the project's BSD 2-Clause licence.
