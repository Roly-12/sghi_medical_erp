#!/usr/bin/env bash
# Build Flutter Web pour Netlify — API_BASE_URL requis (URL Render + /api/v1).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MOBILE="$ROOT/mobile/sghi_mobile"
FLUTTER_VERSION="${FLUTTER_VERSION:-3.32.4}"

if [ -z "${API_BASE_URL:-}" ]; then
  echo "ERREUR: définissez API_BASE_URL sur Netlify (ex. https://sghi-api.onrender.com/api/v1)"
  exit 1
fi

if ! command -v flutter >/dev/null 2>&1; then
  echo "Installation Flutter ${FLUTTER_VERSION}..."
  git clone https://github.com/flutter/flutter.git -b stable --depth 1 /tmp/flutter
  export PATH="/tmp/flutter/bin:$PATH"
  flutter --version
fi

cd "$MOBILE"
flutter pub get
flutter build web --release \
  --dart-define=API_BASE_URL="${API_BASE_URL}"

echo "Build OK → $MOBILE/build/web"
