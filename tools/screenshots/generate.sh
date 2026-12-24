#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

cd "$REPO_ROOT"

echo "1/2 Rendering raw app screenshots via Flutter..."
flutter test tools/screenshots/capture_test.dart

echo "2/2 Compositing store screenshots & editorial feature graphic..."
python3 tools/screenshots/compose.py

echo "Done! Outputs saved in supplemental/screenshots/"
