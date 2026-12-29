#!/usr/bin/env bash
set -e

export FLUTTER_HOME="$HOME/flutter"
export PATH="$FLUTTER_HOME/bin:$PATH"
export PUB_CACHE="$HOME/.pub-cache"

# Keep this in step with the Flutter version the example is developed on.
FLUTTER_VERSION="3.44.2"

if [ ! -d "$FLUTTER_HOME" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 --branch "$FLUTTER_VERSION" "$FLUTTER_HOME"
fi

flutter config --enable-web --no-analytics
flutter precache --web

cd particles_flutter/example
rm -f pubspec.lock
flutter pub get
# Icon fonts are tree-shaken (1.6 MB -> 8 KB); nothing in the app builds
# IconData at runtime.
flutter build web --release
