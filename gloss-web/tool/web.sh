#!/usr/bin/env bash
# Builds jaspr/ for hosting and local/, which opens from disk, in build/ or in
# the folder that BUILD_DIR names. GLOSS_COMMIT is the commit that is checked
# out unless it is set.
set -euo pipefail
cd "$(dirname "$0")/.."
export BUILD_DIR="${BUILD_DIR:-$PWD/build}"
version="$(sed -n 's/^version: //p' app/pubspec.yaml)"
commit="${GLOSS_COMMIT:-$(git rev-parse --short=7 HEAD)}"
rm -rf "$BUILD_DIR/work"
mkdir -p "$BUILD_DIR/work"
(cd web && dart compile js -O2 --no-source-maps "-DGLOSS_VERSION=$version" "-DGLOSS_COMMIT=$commit" \
  web/main.client.dart -o "$BUILD_DIR/work/main.client.dart.js")
(cd app && dart run tool/mcp_file.dart "$BUILD_DIR/work/gloss-mcp.mjs")
python3 -B tool/site.py
rm -r "$BUILD_DIR/work"
