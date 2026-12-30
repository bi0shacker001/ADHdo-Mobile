#!/usr/bin/env bash
# Rebuild the tracked ADHdo native launcher and login assets from the product SVG.
set -euo pipefail
cd "$(dirname "$0")"
exec python3 build-icons.py
