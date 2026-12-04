#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

OVERLAY_YAML="$("$ROOT_DIR/Scripts/prepare_sdk_overlay.sh")"
SWIFT_PM_FLAGS=(--disable-sandbox)
if [[ -n "$OVERLAY_YAML" ]]; then
    SWIFT_PM_FLAGS+=(-Xswiftc -vfsoverlay -Xswiftc "$OVERLAY_YAML" -Xcc -ivfsoverlay -Xcc "$OVERLAY_YAML")
fi

swift run "${SWIFT_PM_FLAGS[@]}" SnipperCoreTests
