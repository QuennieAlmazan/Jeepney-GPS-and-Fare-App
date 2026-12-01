#!/usr/bin/env bash
set -euo pipefail
# Pin the SDK for reproducible Vercel builds; Android signing is never used here.
if ! command -v flutter >/dev/null 2>&1; then
  if [ ! -d /tmp/jeepfare-flutter ]; then
    git clone --filter=blob:none --depth 1 --single-branch --no-tags --branch 3.41.4 https://github.com/flutter/flutter.git /tmp/jeepfare-flutter
  fi
  export PATH="/tmp/jeepfare-flutter/bin:$PATH"
fi
flutter precache --web
node scripts/build_pwa.mjs

