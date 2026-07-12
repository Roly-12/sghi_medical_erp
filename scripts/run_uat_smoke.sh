#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
PYTHON_BIN=${PYTHON_BIN:-}

if [[ -z "$PYTHON_BIN" ]]; then
  if [[ -x "$ROOT_DIR/backend/venv/Scripts/python.exe" ]]; then
    PYTHON_BIN="$ROOT_DIR/backend/venv/Scripts/python.exe"
  elif [[ -x "$ROOT_DIR/backend/venv/bin/python" ]]; then
    PYTHON_BIN="$ROOT_DIR/backend/venv/bin/python"
  else
    PYTHON_BIN="python"
  fi
fi

echo "Running backend Django checks"
cd "$ROOT_DIR/backend/sghi"
"$PYTHON_BIN" manage.py check

echo "Running backend regression tests"
"$PYTHON_BIN" -m pytest -q clinical/tests.py clinical/tests_extended.py clinical/tests_auth_security.py clinical/tests_cdc_security.py billing/tests.py laboratory/tests.py pharmacy/tests.py rh/tests.py

echo "Running frontend production build"
cd "$ROOT_DIR/frontend"
npm run build
