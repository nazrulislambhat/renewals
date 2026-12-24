#!/usr/bin/env bash
# Builds the web app. Vercel runs this for app.tickpocket.com; it works
# anywhere with bash and git. Extra arguments go to `flutter build web`.
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v flutter > /dev/null; then
  git clone --quiet --depth 1 --branch 3.50.4 https://github.com/flutter/flutter.git "$HOME/flutter"
  export PATH="$HOME/flutter/bin:$PATH"
fi
flutter --disable-analytics > /dev/null 2>&1 || true
flutter pub get
# Everything comes from our own address instead of Google's.
flutter build web --release --no-web-resources-cdn --output webapp/dist "$@"
