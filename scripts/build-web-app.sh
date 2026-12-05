#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env.sh

QADA_BASE_HREF="${1:-/}"
QADA_WEB_OUTPUT=build/web-app
printf '%s\n' '922a76b182b6af69b030c8e2fdd3283ecc8e827248b20e4b1f3f3db170b52117  web/sqlite3.wasm' | sha256sum --check
flutter pub get
flutter build web --target lib/main.dart --base-href "$QADA_BASE_HREF" \
  --output "$QADA_WEB_OUTPUT" --no-web-resources-cdn --pwa-strategy=none --no-wasm-dry-run
dart compile js --no-source-maps -O2 -o "$QADA_WEB_OUTPUT/drift_worker.dart.js" lib/storage/drift_worker.dart
rm -f "$QADA_WEB_OUTPUT/drift_worker.dart.js.deps"
touch "$QADA_WEB_OUTPUT/.nojekyll"
