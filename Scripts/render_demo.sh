#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VIDEO_DIR="$ROOT_DIR/build/video"
PREVIEW_DIR="$VIDEO_DIR/previews"
BIN_PATH="$VIDEO_DIR/snipper_video_studio"
LOGO_PATH="$ROOT_DIR/assets/logo.png"
AUDIO_WAV="$VIDEO_DIR/soundtrack.wav"
OUT_MP4="$VIDEO_DIR/snipper-launch.mp4"
OUT_GIF="$VIDEO_DIR/snipper-demo.gif"
PALETTE_PNG="$VIDEO_DIR/palette.png"

mkdir -p "$VIDEO_DIR"

echo "Checking SDK headers..."
OVERLAY_YAML="$("$ROOT_DIR/Scripts/prepare_sdk_overlay.sh")"
SWIFT_FLAGS=(-O)
if [[ -n "$OVERLAY_YAML" ]]; then
    SWIFT_FLAGS+=(-vfsoverlay "$OVERLAY_YAML" -Xcc -ivfsoverlay -Xcc "$OVERLAY_YAML")
fi

echo "Compiling LaunchVideoStudio..."
swiftc "${SWIFT_FLAGS[@]}" "$ROOT_DIR/Tools/LaunchVideoStudio/render.swift" -o "$BIN_PATH"

if [[ "${1:-}" == "--preview" ]]; then
    echo "Rendering preview keyframes..."
    "$BIN_PATH" --preview "$PREVIEW_DIR" "$LOGO_PATH"
    echo "Previews ready in $PREVIEW_DIR"
    exit 0
fi

echo "Generating synchronized soundtrack..."
"$BIN_PATH" --audio "$AUDIO_WAV"

echo "Rendering 1920x1080 @ 60fps MP4..."
"$BIN_PATH" --stream "$LOGO_PATH" | /opt/homebrew/bin/ffmpeg -y \
    -f rawvideo -pixel_format rgba -video_size 1920x1080 -framerate 60 -i - \
    -i "$AUDIO_WAV" \
    -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -movflags +faststart \
    -c:a aac -b:a 192k -shortest \
    "$OUT_MP4"

echo "Generating README GIF (900px, 20fps)..."
/opt/homebrew/bin/ffmpeg -y -ss 5.2 -t 13.8 -i "$OUT_MP4" \
    -vf "fps=20,scale=900:-1:flags=lanczos,palettegen=stats_mode=diff" \
    "$PALETTE_PNG"

/opt/homebrew/bin/ffmpeg -y -ss 5.2 -t 13.8 -i "$OUT_MP4" -i "$PALETTE_PNG" \
    -lavfi "fps=20,scale=900:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle" \
    "$OUT_GIF"

rm -f "$PALETTE_PNG" "$AUDIO_WAV"

echo "Done:"
ls -lh "$OUT_MP4" "$OUT_GIF"
