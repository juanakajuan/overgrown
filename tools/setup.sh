#!/bin/sh
# Downloads the CC0 assets (about 300 MB), thins the tree, imports the project.
# Pass --force to re-verify Poly Haven MD5s and re-run Godot --import even when already seeded.
set -e
cd "$(dirname "$0")/.."
force=0
for arg in "$@"; do
	[ "$arg" = "--force" ] && force=1
done

copy_tree() {
	cp --reflink=auto "$@" 2>/dev/null || cp "$@"
}

# A linked worktree starts from the main checkout's assets and import cache. Existing files are kept.
main=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)")
if [ ! -d .godot ] && [ "$main" != "$PWD" ] && [ -d "$main/.godot/imported" ]; then
	for kind in hdri textures models; do
		[ -d "$main/assets/$kind" ] && copy_tree -Rn "$main/assets/$kind" assets/ || true
	done
	copy_tree -R "$main/.godot" .
fi

classes_stale() {
	cache=.godot/global_script_class_cache.cfg
	[ -f "$cache" ] || return 0
	for cls in $(sed -n 's/^class_name[[:space:]]\+\([A-Za-z0-9_]\+\).*/\1/p' scripts/*.gd 2>/dev/null); do
		grep -q "&\"$cls\"" "$cache" || return 0
	done
	return 1
}

if [ "$force" -eq 1 ] || [ ! -d .godot/imported ] || [ ! -f assets/models/tree/tree.glb ] || [ ! -f assets/models/food_apple_01/food_apple_01.gltf ] || [ ! -f assets/models/american_bullfrog/american_bullfrog.glb ]; then
	python3 tools/fetch_assets.py
	[ -f assets/models/tree/tree.glb ] || { mkdir -p assets/models/tree; blender -b --factory-startup -P tools/build_tree.py; }
	godot --headless --path . --import
elif classes_stale; then
	godot --headless --path . --import
fi
