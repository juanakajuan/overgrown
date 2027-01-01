#!/usr/bin/env bash
# Build and package release desktop binaries for Overgrown using export_presets.cfg.
# Usage:
#   tools/export.sh [linux|windows|all] [--check|--dry-run] [--skip-checks] [--version VER] [--out-dir DIR]
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
TARGET="linux"
TARGET_SET=0
DRY_RUN=0
SKIP_CHECKS=0
VERSION="${OVERGROWN_VERSION:-}"
OUT_DIR=""

usage() {
	cat <<'EOF'
Usage:
  tools/export.sh [linux|windows|all] [options]

Options:
  --check, --dry-run   Validate Godot, templates, presets, and pre-export checks without building binaries.
  --skip-checks        Skip the headless pre-export gameplay/save check suite.
  --version VER        Release version tag for archive names (default: git tag or v1.0.0-<sha>).
  --out-dir DIR        Output directory for release archives (default: build/release).
  -h, --help           Show this help.
EOF
}

while [ $# -gt 0 ]; do
	case "$1" in
		linux|windows|all)
			if [ "$TARGET_SET" -eq 1 ]; then
				echo "ERROR: multiple targets specified ('$TARGET' and '$1')." >&2
				exit 2
			fi
			TARGET="$1"
			TARGET_SET=1
			shift
			;;
		--check|--dry-run)
			DRY_RUN=1
			shift
			;;
		--skip-checks)
			SKIP_CHECKS=1
			shift
			;;
		--version)
			[ $# -ge 2 ] || { echo "ERROR: --version requires a value." >&2; exit 2; }
			VERSION="$2"
			shift 2
			;;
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

if [ -z "$VERSION" ]; then
	if tag="$(git -C "$ROOT" describe --tags --exact-match 2>/dev/null || true)" && [ -n "$tag" ]; then
		VERSION="$tag"
	else
		short_sha="$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null || echo dev)"
		VERSION="v1.0.0-${short_sha}"
	fi
fi
SAFE_VERSION="$(printf '%s' "$VERSION" | tr -c 'A-Za-z0-9._-' '-')"

if [ -z "$OUT_DIR" ]; then
	OUT_DIR="$ROOT/build/release"
else
	case "$OUT_DIR" in
		/*) ;;
		*) OUT_DIR="$ROOT/$OUT_DIR" ;;
	esac
fi

# 1. Validate Godot binary and minimum version (4.8+).
if ! command -v godot >/dev/null 2>&1; then
	echo "ERROR: godot 4.8+ is required on PATH." >&2
	exit 1
fi

GODOT_RAW_VER="$(godot --version 2>&1 | head -n1 | tr -d '\r')"
GODOT_MAJOR="$(printf '%s' "$GODOT_RAW_VER" | awk -F. '{print $1}')"
GODOT_MINOR="$(printf '%s' "$GODOT_RAW_VER" | awk -F. '{print $2}')"
GODOT_STATUS="$(printf '%s' "$GODOT_RAW_VER" | awk -F. '{print $3}')"
if ! printf '%s' "$GODOT_MAJOR" | grep -Eq '^[0-9]+$' || ! printf '%s' "$GODOT_MINOR" | grep -Eq '^[0-9]+$'; then
	echo "ERROR: could not parse Godot version from '$GODOT_RAW_VER'." >&2
	exit 1
fi
if [ "$GODOT_MAJOR" -lt 4 ] || { [ "$GODOT_MAJOR" -eq 4 ] && [ "$GODOT_MINOR" -lt 8 ]; }; then
	echo "ERROR: Godot 4.8+ required, found $GODOT_RAW_VER." >&2
	exit 1
fi
echo "OK: Godot $GODOT_RAW_VER"

# 2. Validate project files, import cache, and seeded assets.
for req in "$ROOT/project.godot" "$ROOT/export_presets.cfg" "$ROOT/assets/models/tree/tree.glb"; do
	if [ ! -f "$req" ]; then
		echo "ERROR: missing required file '$req'. Run: sh tools/setup.sh" >&2
		exit 1
	fi
done
if [ ! -d "$ROOT/.godot/imported" ]; then
	echo "ERROR: missing '$ROOT/.godot/imported'. Run: sh tools/setup.sh" >&2
	exit 1
fi
echo "OK: project files and import cache present"

# 3. Validate export templates for requested target(s).
DATA_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}"
TEMPLATE_KEY="${GODOT_MAJOR}.${GODOT_MINOR}.${GODOT_STATUS:-stable}"
TEMPLATE_DIR="$DATA_ROOT/godot/export_templates/$TEMPLATE_KEY"

check_template() {
	local file="$1"
	local label="$2"
	if [ ! -f "$TEMPLATE_DIR/$file" ]; then
		cat >&2 <<EOF
ERROR: missing $label export template:
  $TEMPLATE_DIR/$file

Install Godot $TEMPLATE_KEY export templates via one of:
  1. Godot Editor -> Editor -> Manage Export Templates -> Download and Install
  2. Download Godot_v${GODOT_MAJOR}.${GODOT_MINOR}-${GODOT_STATUS:-stable}_export_templates.tpz
     and extract its 'templates/' files into:
     $TEMPLATE_DIR/
EOF
		exit 1
	fi
	echo "OK: template $label ($TEMPLATE_DIR/$file)"
}

check_preset() {
	local preset_name="$1"
	if ! grep -Fq "name=\"$preset_name\"" "$ROOT/export_presets.cfg"; then
		echo "ERROR: preset '$preset_name' not found in export_presets.cfg." >&2
		exit 1
	fi
}

case "$TARGET" in
	linux)
		check_preset "Linux"
		check_template "linux_release.x86_64" "Linux x86_64"
		;;
	windows)
		check_preset "Windows Desktop"
		check_template "windows_release_x86_64.exe" "Windows x86_64"
		;;
	all)
		check_preset "Linux"
		check_preset "Windows Desktop"
		check_template "linux_release.x86_64" "Linux x86_64"
		check_template "windows_release_x86_64.exe" "Windows x86_64"
		;;
esac

# 4. Run pre-export headless gameplay & save checks inside an isolated XDG_DATA_HOME.
if [ "$SKIP_CHECKS" -eq 0 ]; then
	CHECK_TMP="$(mktemp -d "${TMPDIR:-/tmp}/overgrown-export-check.XXXXXX")"
	trap 'rm -rf "$CHECK_TMP"' EXIT
	echo "Running pre-export check suite..."
	if ! XDG_DATA_HOME="$CHECK_TMP" godot --headless --audio-driver Dummy --path "$ROOT" --fixed-fps 60 -- --check >"$CHECK_TMP/check.log" 2>&1; then
		echo "ERROR: pre-export check suite failed. Last 30 lines:" >&2
		tail -n 30 "$CHECK_TMP/check.log" >&2
		exit 1
	fi
	echo "OK: pre-export check suite passed"
else
	echo "SKIP: pre-export checks (--skip-checks)"
fi

if [ "$DRY_RUN" -eq 1 ]; then
	echo "DRY-RUN: export validation passed (target=$TARGET version=$SAFE_VERSION)"
	case "$TARGET" in
		linux|all)
			echo "  would export: Linux -> $ROOT/build/linux/overgrown.x86_64"
			echo "  would package: $OUT_DIR/overgrown-${SAFE_VERSION}-linux-x86_64.tar.gz"
			;;
	esac
	case "$TARGET" in
		windows|all)
			echo "  would export: Windows Desktop -> $ROOT/build/windows/overgrown.exe"
			echo "  would package: $OUT_DIR/overgrown-${SAFE_VERSION}-windows-x86_64.zip"
			;;
	esac
	exit 0
fi

mkdir -p "$OUT_DIR"
ARCHIVES=()

package_linux() {
	local bin="$ROOT/build/linux/overgrown.x86_64"
	local stage="$ROOT/build/stage/overgrown-${SAFE_VERSION}-linux-x86_64"
	local archive="$OUT_DIR/overgrown-${SAFE_VERSION}-linux-x86_64.tar.gz"
	rm -rf "$stage"
	mkdir -p "$stage"
	chmod +x "$bin"
	cp "$bin" "$stage/overgrown.x86_64"
	tar -C "$ROOT/build/stage" -czf "$archive" "overgrown-${SAFE_VERSION}-linux-x86_64"
	tar -tzf "$archive" >/dev/null
	rm -rf "$stage"
	ARCHIVES+=("$archive")
	echo "OK: packaged $archive"
}

package_windows() {
	local bin="$ROOT/build/windows/overgrown.exe"
	local stage="$ROOT/build/stage/overgrown-${SAFE_VERSION}-windows-x86_64"
	local archive="$OUT_DIR/overgrown-${SAFE_VERSION}-windows-x86_64.zip"
	rm -rf "$stage" "$archive"
	mkdir -p "$stage"
	cp "$bin" "$stage/overgrown.exe"
	if command -v zip >/dev/null 2>&1; then
		(cd "$ROOT/build/stage" && zip -qr "$archive" "overgrown-${SAFE_VERSION}-windows-x86_64")
	elif command -v python3 >/dev/null 2>&1; then
		python3 - "$ROOT/build/stage" "overgrown-${SAFE_VERSION}-windows-x86_64" "$archive" <<'PY'
import os, sys, zipfile
base, folder, out = sys.argv[1], sys.argv[2], sys.argv[3]
with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    root = os.path.join(base, folder)
    for dirpath, _, filenames in os.walk(root):
        for fn in filenames:
            full = os.path.join(dirpath, fn)
            zf.write(full, os.path.relpath(full, base))
PY
	else
		echo "ERROR: neither 'zip' nor 'python3' is available to create $archive." >&2
		exit 1
	fi
	rm -rf "$stage"
	ARCHIVES+=("$archive")
	echo "OK: packaged $archive"
}

export_one() {
	local preset="$1"
	local rel_out="$2"
	local abs_out="$ROOT/$rel_out"
	mkdir -p "$(dirname "$abs_out")"
	echo "Exporting $preset -> $rel_out"
	if ! godot --headless --path "$ROOT" --export-release "$preset" "$abs_out"; then
		echo "ERROR: export failed for '$preset'." >&2
		exit 1
	fi
	if [ ! -s "$abs_out" ]; then
		echo "ERROR: exported binary missing or empty at '$abs_out'." >&2
		exit 1
	fi
	echo "OK: exported $abs_out ($(du -h "$abs_out" | awk '{print $1}'))"
}

case "$TARGET" in
	linux)
		export_one "Linux" "build/linux/overgrown.x86_64"
		package_linux
		;;
	windows)
		export_one "Windows Desktop" "build/windows/overgrown.exe"
		package_windows
		;;
	all)
		export_one "Linux" "build/linux/overgrown.x86_64"
		package_linux
		export_one "Windows Desktop" "build/windows/overgrown.exe"
		package_windows
		;;
esac

if command -v sha256sum >/dev/null 2>&1 && [ "${#ARCHIVES[@]}" -gt 0 ]; then
	(cd "$OUT_DIR" && sha256sum "${ARCHIVES[@]##*/}" > SHA256SUMS.txt)
	echo "OK: wrote $OUT_DIR/SHA256SUMS.txt"
fi
