#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${1:-1.0.0}"
APP_NAME="Snipper"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
LOGO_PNG="$ROOT_DIR/assets/logo.png"
ICON_PNG="$BUILD_DIR/icon_1024.png"

echo "Checking SDK headers..."
OVERLAY_YAML="$("$ROOT_DIR/Scripts/prepare_sdk_overlay.sh")"
SWIFT_PM_FLAGS=(--disable-sandbox)
SWIFT_DIRECT_FLAGS=()
if [[ -n "$OVERLAY_YAML" ]]; then
    echo "Using local SDK VFS overlay: $OVERLAY_YAML"
    SWIFT_PM_FLAGS+=(-Xswiftc -vfsoverlay -Xswiftc "$OVERLAY_YAML" -Xcc -ivfsoverlay -Xcc "$OVERLAY_YAML")
    SWIFT_DIRECT_FLAGS+=(-vfsoverlay "$OVERLAY_YAML" -Xcc -ivfsoverlay -Xcc "$OVERLAY_YAML")
fi

echo "Building $APP_NAME (release)..."
swift build -c release --product "$APP_NAME" "${SWIFT_PM_FLAGS[@]}"

BIN_DIR="$(swift build -c release --product "$APP_NAME" "${SWIFT_PM_FLAGS[@]}" --show-bin-path)"
BIN_PATH="$BIN_DIR/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: Release binary not found at $BIN_PATH"
    exit 1
fi

rm -rf "$APP_BUNDLE" "$ICONSET_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$ICONSET_DIR"

if [[ -f "$LOGO_PNG" ]]; then
    cp "$LOGO_PNG" "$ICON_PNG"
else
    echo "Generating fallback app icon..."
    swift "${SWIFT_DIRECT_FLAGS[@]}" - "$ICON_PNG" <<'SWIFT'
import AppKit

let outputPath = CommandLine.arguments[1]
let size = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let fullRect = NSRect(x: 100, y: 100, width: 824, height: 824)
let bgPath = NSBezierPath(roundedRect: fullRect, xRadius: 185, yRadius: 185)
let gradient = NSGradient(
    colors: [
        NSColor(calibratedRed: 0.14, green: 0.45, blue: 0.96, alpha: 1.0),
        NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.86, alpha: 1.0)
    ]
)!
gradient.draw(in: bgPath, angle: -45)
NSGraphicsContext.restoreGraphicsState()

let data = rep.representation(using: .png, properties: [:])!
try data.write(to: URL(fileURLWithPath: outputPath))
SWIFT
fi

echo "Packaging AppIcon.icns..."
for sz in 16 32 128 256 512; do
    sips -z "$sz" "$sz" "$ICON_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z "$sz2" "$sz2" "$ICON_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}@2x.png" >/dev/null
done

python3 - "$ICONSET_DIR" "$RESOURCES_DIR/AppIcon.icns" <<'PY'
import os, struct, sys

iconset_dir, output_icns = sys.argv[1], sys.argv[2]
mapping = [
    (b"icp4", "icon_16x16.png"),
    (b"icp5", "icon_32x32.png"),
    (b"ic11", "icon_16x16@2x.png"),
    (b"icp6", "icon_32x32@2x.png"),
    (b"ic12", "icon_32x32@2x.png"),
    (b"ic07", "icon_128x128.png"),
    (b"ic13", "icon_128x128@2x.png"),
    (b"ic08", "icon_256x256.png"),
    (b"ic14", "icon_256x256@2x.png"),
    (b"ic09", "icon_512x512.png"),
    (b"ic10", "icon_512x512@2x.png"),
]

chunks = bytearray()
for ostype, filename in mapping:
    path = os.path.join(iconset_dir, filename)
    with open(path, "rb") as f:
        png = f.read()
    chunks.extend(ostype)
    chunks.extend(struct.pack(">I", len(png) + 8))
    chunks.extend(png)

total_len = len(chunks) + 8
with open(output_icns, "wb") as out:
    out.write(b"icns")
    out.write(struct.pack(">I", total_len))
    out.write(chunks)
PY
rm -rf "$ICONSET_DIR" "$ICON_PNG"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

# Bundle localization resources cleanly for both Bundle.main and SwiftPM Bundle.module
for lproj in "$ROOT_DIR"/Sources/SnipperCore/Resources/*.lproj; do
    if [[ -d "$lproj" ]]; then
        cp -R "$lproj" "$RESOURCES_DIR/"
    fi
done

if [[ -d "$BIN_DIR/Snipper_SnipperCore.bundle" ]]; then
    cp -R "$BIN_DIR/Snipper_SnipperCore.bundle" "$RESOURCES_DIR/"
fi

cat > "$CONTENTS_DIR/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Snipper</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.snipper.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Snipper</string>
    <key>CFBundleDisplayName</key>
    <string>Snipper</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
echo "Signing $APP_BUNDLE (identity: $CODESIGN_IDENTITY)..."
codesign --force --deep --sign "$CODESIGN_IDENTITY" "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "Built $APP_BUNDLE successfully."
