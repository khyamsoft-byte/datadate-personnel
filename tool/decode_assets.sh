#!/usr/bin/env bash
# Restore binary assets (fonts, PNG icons/images) from base64 text files.
# The GitHub snapshot upload only carries UTF-8 text, so binaries live in
# tool/assets_b64/ mirroring their original paths with a .b64 suffix.
set -euo pipefail
cd "$(dirname "$0")/.."
find tool/assets_b64 -name '*.b64' -print0 | while IFS= read -r -d '' f; do
  dest="${f#tool/assets_b64/}"
  dest="${dest%.b64}"
  mkdir -p "$(dirname "$dest")"
  base64 -d "$f" > "$dest"
done
echo "Binary assets restored."
