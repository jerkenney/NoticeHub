#!/bin/bash
# Convert the approved master image into the standard macOS icon representations.
set -euo pipefail
cd "$(dirname "$0")/.."
stage="$(mktemp -d "${TMPDIR:-/tmp}/noticehub-icon.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/NoticeHub.iconset"
for size in 16 32 128 256 512; do
    /usr/bin/sips -z "$size" "$size" "Resources/NoticeHub-icon.png" --out "$stage/NoticeHub.iconset/icon_${size}x${size}.png" >/dev/null
    doubled=$((size * 2))
    /usr/bin/sips -z "$doubled" "$doubled" "Resources/NoticeHub-icon.png" --out "$stage/NoticeHub.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/iconutil -c icns "$stage/NoticeHub.iconset" -o "Resources/NoticeHub.icns"
