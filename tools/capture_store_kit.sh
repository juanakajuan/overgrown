#!/usr/bin/env bash
# Automated Store-Kit Capture for Overgrown v1.0.0.
# Renders 5 clean 1920x1080 Vulkan Forward+ screenshots (all 4 lawns + Dock Shop & Buddy Hats)
# and a looping timelapse WebM + GIF clip.
# Usage:
#   tools/capture_store_kit.sh [--out-dir DIR]
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
OUT_DIR="/home/juanix/Pictures/overgrown-v1-kit"

usage() {
	cat <<'EOF'
Usage:
  tools/capture_store_kit.sh [--out-dir DIR]

Captures into DIR (default: /home/juanix/Pictures/overgrown-v1-kit):
  - 01_title_front_lawn.png         (1920x1080 Title / Front Lawn)
  - 02_orchard_golden_hour.png      (1920x1080 Orchard Golden Hour, Photo Mode UI hidden)
  - 03_pond_wetlands.png            (1920x1080 Pond Wetlands, Photo Mode UI hidden)
  - 04_greenhouse_conservatory.png  (1920x1080 Greenhouse Conservatory, Photo Mode UI hidden)
  - 05_dock_shop_buddy_hats.png     (1920x1080 Dock Shop + Buddy Hats & Customization)
  - overgrown_timelapse.webm        (1280x720 looping VP9 timelapse clip)
  - overgrown_timelapse.gif         (800x450 looping palette-optimized GIF)
EOF
}

while [ $# -gt 0 ]; do
	case "$1" in
		--out-dir)
			[ $# -ge 2 ] || { echo "ERROR: --out-dir requires a value." >&2; exit 2; }
			OUT_DIR="$2"
			shift 2
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			echo "ERROR: unknown argument '$1'." >&2
			usage >&2
			exit 2
			;;
	esac
done

case "$OUT_DIR" in
	/*) ;;
	*) OUT_DIR="$PWD/$OUT_DIR" ;;
esac

for bin in godot gamescope ffmpeg; do
	if ! command -v "$bin" >/dev/null 2>&1; then
		echo "ERROR: required tool '$bin' not found on PATH." >&2
		exit 1
	fi
done

for req in "$ROOT/project.godot" "$ROOT/assets/models/tree/tree.glb"; do
	if [ ! -f "$req" ]; then
		echo "ERROR: missing '$req'. Run: sh tools/setup.sh" >&2
		exit 1
	fi
done
if [ ! -d "$ROOT/.godot/imported" ]; then
	echo "ERROR: missing '$ROOT/.godot/imported'. Run: sh tools/setup.sh" >&2
	exit 1
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/overgrown-store-kit.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

DATA_DIR="$TMP_DIR/xdg_data"
FRAMES_DIR="$TMP_DIR/timelapse_frames"
mkdir -p "$DATA_DIR" "$FRAMES_DIR" "$OUT_DIR"

capture_single() {
	local out_png="$1"
	local log_name="$2"
	shift 2
	(
		cd "$ROOT"
		XDG_DATA_HOME="$DATA_DIR" gamescope --backend headless -W 1920 -H 1080 -w 1920 -h 1080 -- \
			godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- \
			--preview "$@" "--screenshot=$out_png"
	) >"$TMP_DIR/${log_name}.log" 2>&1 || {
		echo "ERROR: screenshot capture '$log_name' failed. Log tail:" >&2
		tail -n 40 "$TMP_DIR/${log_name}.log" >&2
		exit 1
	}
}

# 1. Capture 5 clean 1920x1080 store screenshots in isolated Vulkan runs so UI modes never bleed.
echo "Capturing 5 store screenshots at 1920x1080..."
capture_single "$OUT_DIR/01_title_front_lawn.png" "shot01" \
	--lawn=front --progress=38 --weather=clear --title --wait=0.4

capture_single "$OUT_DIR/02_orchard_golden_hour.png" "shot02" \
	--lawn=orchard --progress=62 --golden=72 --weather=clear --blades=8 --buddies=2 \
	--buddy1-mode=Hunter --buddy1-paint=buttercup --buddy1-hat=straw_hat --buddy1-pos=-3.2,2.2 \
	--buddy2-mode=Sweeper --buddy2-paint=mint_leaf --buddy2-hat=sprout_cap --buddy2-pos=3.4,1.6 \
	--mower=0,3 --camera=1.0,6.5,14.5,-1.0,1.2,-2.0 \
	--unlock-cosmetics --paint=orchard_red --decal=daisy_trim --topper=golden_apple \
	--photo-mode --photo-hide-ui --wait=0.4

capture_single "$OUT_DIR/03_pond_wetlands.png" "shot03" \
	--lawn=pond --progress=58 --weather=clear --blades=10 --buddies=2 --reed_cutter=3 \
	--buddy1-mode=Sweeper --buddy1-paint=sky_blue --buddy1-hat=hard_hat --buddy1-pos=-5.2,6.4 \
	--buddy2-mode=Edges --buddy2-paint=lavender --buddy2-hat=sprout_cap --buddy2-pos=3.8,6.2 \
	--mower=-2,7 --camera=0.5,8.2,11.5,0.0,0.4,-2.5 \
	--unlock-cosmetics --paint=pond_teal --decal=racing_stripe --headlight=warm_lantern --topper=sprout_leaf \
	--photo-mode --photo-hide-ui --wait=0.4

capture_single "$OUT_DIR/04_greenhouse_conservatory.png" "shot04" \
	--lawn=greenhouse --progress=56 --golden=35 --weather=clear --blades=12 --buddies=2 \
	--vine_shears=3 --solar_canopy=3 \
	--buddy1-mode=Sweeper --buddy1-paint=berry_coral --buddy1-hat=straw_hat --buddy1-pos=-4.2,2.6 \
	--buddy2-mode=Hunter --buddy2-paint=buttercup --buddy2-hat=hard_hat --buddy2-pos=4.4,1.8 \
	--mower=-0.5,4.2 --camera=1.2,7.2,15.2,-0.5,1.4,-3.0 \
	--unlock-cosmetics --paint=midnight_gold --decal=golden_leaf --headlight=twin_rally --topper=golden_apple \
	--photo-mode --photo-hide-ui --wait=0.4

capture_single "$OUT_DIR/05_dock_shop_buddy_hats.png" "shot05" \
	--lawn=greenhouse --progress=64 --golden=42 --buddies=2 --vine_shears=2 --solar_canopy=2 \
	--buddy1-mode=Pause --buddy1-paint=berry_coral --buddy1-hat=straw_hat \
	--buddy2-mode=Pause --buddy2-paint=mint_leaf --buddy2-hat=sprout_cap \
	--dock --shop --shop-tab=style \
	--unlock-cosmetics --paint=midnight_gold --decal=golden_leaf --headlight=twin_rally --topper=golden_apple \
	--wait=0.4

for shot in \
	01_title_front_lawn.png \
	02_orchard_golden_hour.png \
	03_pond_wetlands.png \
	04_greenhouse_conservatory.png \
	05_dock_shop_buddy_hats.png; do
	path="$OUT_DIR/$shot"
	if [ ! -s "$path" ]; then
		echo "ERROR: missing or empty screenshot '$path'." >&2
		exit 1
	fi
done

# 2. Capture 1280x720 timelapse frame sequence and encode looping WebM + GIF.
CLIP_SHOTS="$TMP_DIR/clip_shots.txt"
: > "$CLIP_SHOTS"
frame_idx=0
for pct in 0 4 8 12 16 20 24 28 32 36 40 44 48 52 56 60 64 68 72 76 80 84 88 92 96 100; do
	frame_idx=$((frame_idx + 1))
	printf '%s/frame_%03d.png --lawn=front --progress=96 --weather=clear --timelapse --timelapse-at=%d\n' \
		"$FRAMES_DIR" "$frame_idx" "$pct" >> "$CLIP_SHOTS"
done

echo "Capturing timelapse sequence ($frame_idx frames at 1280x720)..."
(
	cd "$ROOT"
	XDG_DATA_HOME="$DATA_DIR" gamescope --backend headless -W 1280 -H 720 -w 1280 -h 720 -- \
		godot --display-driver x11 --audio-driver Dummy --fixed-fps 30 --path . -- \
		--preview "--shots-file=$CLIP_SHOTS"
) >"$TMP_DIR/clip.log" 2>&1 || {
	echo "ERROR: timelapse capture failed. Log tail:" >&2
	tail -n 40 "$TMP_DIR/clip.log" >&2
	exit 1
}

# Hold the final restored frame briefly so the loop breathes before resetting.
last_frame="$(printf '%s/frame_%03d.png' "$FRAMES_DIR" "$frame_idx")"
for hold in 1 2 3 4 5 6; do
	frame_idx=$((frame_idx + 1))
	cp "$last_frame" "$(printf '%s/frame_%03d.png' "$FRAMES_DIR" "$frame_idx")"
done

WEBM_OUT="$OUT_DIR/overgrown_timelapse.webm"
GIF_OUT="$OUT_DIR/overgrown_timelapse.gif"
PALETTE="$TMP_DIR/palette.png"

echo "Encoding $WEBM_OUT and $GIF_OUT..."
ffmpeg -y -loglevel error -framerate 10 -i "$FRAMES_DIR/frame_%03d.png" \
	-c:v libvpx-vp9 -pix_fmt yuv420p -crf 28 -b:v 0 "$WEBM_OUT"

ffmpeg -y -loglevel error -framerate 10 -i "$FRAMES_DIR/frame_%03d.png" \
	-vf "fps=10,scale=800:-1:flags=lanczos,palettegen=stats_mode=diff" "$PALETTE"
ffmpeg -y -loglevel error -framerate 10 -i "$FRAMES_DIR/frame_%03d.png" -i "$PALETTE" \
	-lavfi "fps=10,scale=800:-1:flags=lanczos[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=3" \
	-loop 0 "$GIF_OUT"

for artifact in "$WEBM_OUT" "$GIF_OUT"; do
	if [ ! -s "$artifact" ]; then
		echo "ERROR: missing or empty clip '$artifact'." >&2
		exit 1
	fi
done

echo "OK: store kit generated in $OUT_DIR"
ls -lh "$OUT_DIR/01_title_front_lawn.png" \
	"$OUT_DIR/02_orchard_golden_hour.png" \
	"$OUT_DIR/03_pond_wetlands.png" \
	"$OUT_DIR/04_greenhouse_conservatory.png" \
	"$OUT_DIR/05_dock_shop_buddy_hats.png" \
	"$WEBM_OUT" "$GIF_OUT"
