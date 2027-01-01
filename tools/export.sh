#!/usr/bin/env sh
# Build release desktop binaries for Overgrown using export_presets.cfg.
# Usage: sh tools/export.sh [linux|windows|all]
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
TARGET="${1:-linux}"

if ! command -v godot >/dev/null 2>&1; then
	echo "ERROR: godot 4.8+ is required on PATH." >&2
	exit 1
fi

export_one() {
	preset="$1"
	out="$2"
	mkdir -p "$(dirname "$ROOT/$out")"
	echo "Exporting $preset -> $out"
	if ! godot --headless --path "$ROOT" --export-release "$preset" "$ROOT/$out"; then
		echo "ERROR: Export failed for '$preset'. Ensure Godot 4.8 export templates are installed (Editor -> Manage Export Templates)." >&2
		exit 1
	fi
	echo "OK: $ROOT/$out"
}

case "$TARGET" in
	linux)
		export_one "Linux" "build/linux/overgrown.x86_64"
		;;
	windows)
		export_one "Windows Desktop" "build/windows/overgrown.exe"
		;;
	all)
		export_one "Linux" "build/linux/overgrown.x86_64"
		export_one "Windows Desktop" "build/windows/overgrown.exe"
		;;
	*)
		echo "Usage: $0 [linux|windows|all]" >&2
		exit 2
		;;
esac
