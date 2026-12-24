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
# Cloudflare lets browsers keep .js files for hours. A new address for each
# build means a new version is picked up on the next visit.
stamp=$(sha256sum webapp/dist/main.dart.js | cut -c1-12)
sed -i "s/\"mainJsPath\":\"main.dart.js\"/\"mainJsPath\":\"main.dart.js?v=$stamp\"/" webapp/dist/flutter_bootstrap.js
sed -i "s/src=\"flutter_bootstrap.js\"/src=\"flutter_bootstrap.js?v=$stamp\"/" webapp/dist/index.html
grep -q "main.dart.js?v=$stamp" webapp/dist/flutter_bootstrap.js
grep -q "flutter_bootstrap.js?v=$stamp" webapp/dist/index.html
